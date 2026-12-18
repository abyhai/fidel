import 'dart:math';

import '../games/framework/game_configuration.dart';
import '../learning/learning_evidence.dart';
import '../profiles/child_profile.dart';
import 'skill_mastery.dart';

enum AdaptiveReason { recovery, dueReview, newTarget }

enum AdaptiveSupport { standard, offerHint }

final class AdaptiveRecommendation {
  const AdaptiveRecommendation(this.target, this.reason, this.support);
  final SkillTarget target;
  final AdaptiveReason reason;
  final AdaptiveSupport support;
}

/// No automatic cross-skill prerequisites or structural confusion claims.
/// Supplied prerequisite edges must come from a separately reviewed policy.
final class AdaptiveTarget {
  AdaptiveTarget(this.target, {Iterable<SkillTarget> prerequisites = const []})
      : prerequisites = List.unmodifiable(prerequisites) {
    target.item.validate();
    if (this.prerequisites.contains(target)) {
      throw ArgumentError('A target cannot require itself');
    }
  }
  final SkillTarget target;
  final List<SkillTarget> prerequisites;
}

final class AdaptivePlan {
  AdaptivePlan(this.generatedAt, this.choices,
      Iterable<AdaptiveRecommendation> recommendations)
      : recommendations = List.unmodifiable(recommendations);
  final DateTime generatedAt;
  final int choices;
  final List<AdaptiveRecommendation> recommendations;
  String get rulesVersion => adaptiveRulesVersion;
}

final class AdaptivePlanner {
  AdaptivePlanner({required this.clock, required this.random});
  final DateTime Function() clock;
  final Random random;

  AdaptivePlan build({
    required String learnerId,
    required AgeBand ageBand,
    required Iterable<AdaptiveTarget> candidates,
    required Iterable<LearningAttempt> attempts,
    Map<SkillTarget, SkillMastery>? retainedStates,
  }) {
    final now = clock();
    final catalog = <SkillTarget, AdaptiveTarget>{};
    for (final candidate in candidates) {
      if (catalog.containsKey(candidate.target)) {
        throw ArgumentError('Duplicate adaptive target');
      }
      catalog[candidate.target] = candidate;
    }
    for (final candidate in catalog.values) {
      if (candidate.prerequisites.any((key) => !catalog.containsKey(key))) {
        throw ArgumentError('Unknown prerequisite');
      }
    }
    // Reject cycles rather than quietly returning an empty recommendation.
    final visiting = <SkillTarget>{};
    final visited = <SkillTarget>{};
    void visit(SkillTarget key) {
      if (visited.contains(key)) return;
      if (!visiting.add(key)) throw ArgumentError('Cyclic prerequisites');
      for (final prerequisite in catalog[key]!.prerequisites) {
        visit(prerequisite);
      }
      visiting.remove(key);
      visited.add(key);
    }

    for (final key in catalog.keys) {
      visit(key);
    }
    final projected = const SkillMasteryProjector().project(
        learnerId: learnerId,
        targets: catalog.keys,
        attempts: attempts,
        now: now);
    final states = {
      for (final key in catalog.keys)
        key: retainedStates?[key] ?? projected[key]!
    };
    final review = <AdaptiveRecommendation>[];
    final fresh = <AdaptiveRecommendation>[];
    // Canonical input ordering before random tie-breaking is reproducible on
    // VM and browser when supplied the existing SeededGameRandom.
    final keys = catalog.keys.toList()
      ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    for (final key in keys) {
      if (catalog[key]!.prerequisites.any((required) =>
          states[required]!.confidence != SkillConfidence.spacedEvidence)) {
        continue;
      }
      final state = states[key]!;
      final support = state.supportNeeded >= 2
          ? AdaptiveSupport.offerHint
          : AdaptiveSupport.standard;
      if (state.attempts == 0) {
        fresh.add(
            AdaptiveRecommendation(key, AdaptiveReason.newTarget, support));
      } else if (state.dueAt != null && !state.dueAt!.isAfter(now)) {
        review.add(AdaptiveRecommendation(
            key,
            state.reviewStage == 0
                ? AdaptiveReason.recovery
                : AdaptiveReason.dueReview,
            support));
      }
    }
    fresh.shuffle(random);
    review.shuffle(random);
    final tieOrder = {
      for (var i = 0; i < review.length; i++) review[i].target: i
    };
    review.sort((a, b) {
      final priority = (a.reason == AdaptiveReason.recovery ? 0 : 1)
          .compareTo(b.reason == AdaptiveReason.recovery ? 0 : 1);
      if (priority != 0) return priority;
      final due = states[a.target]!.dueAt!.compareTo(states[b.target]!.dueAt!);
      return due != 0
          ? due
          : tieOrder[a.target]!.compareTo(tieOrder[b.target]!);
    });
    final defaults = MatchingDefaults(ageBand);
    final chosen = <AdaptiveRecommendation>[];
    // Reserve one slot for new material when both pools exist; fill remaining
    // capacity with due review, then new targets. Never repeat or review early.
    final reviewLimit = fresh.isEmpty ? defaults.length : defaults.length - 1;
    chosen.addAll(review.take(reviewLimit));
    chosen.addAll(fresh.take(defaults.length - chosen.length));
    return AdaptivePlan(now, defaults.choices, chosen);
  }
}
