import '../curriculum/curriculum_reference.dart';
import '../learning/learning_evidence.dart';

/// Engineering thresholds pending educational review; never reading ability.
const adaptiveRulesVersion = 'adaptive.provisional.1';

final class SkillTarget {
  const SkillTarget(this.skill, this.item);
  final LearningSkill skill;
  final CurriculumItemReference item;

  String get sortKey =>
      '${skill.name}:${item.curriculumVersion}:${item.itemId}';

  @override
  bool operator ==(Object other) =>
      other is SkillTarget && skill == other.skill && item == other.item;
  @override
  int get hashCode => Object.hash(skill, item);
}

enum SkillConfidence { unseen, developing, provisional, spacedEvidence }

/// Reconstructed only from available committed evidence. No legacy inference.
final class SkillMastery {
  const SkillMastery({
    this.independentCorrect = 0,
    this.assistedCorrect = 0,
    this.incorrect = 0,
    this.independentStreak = 0,
    this.reviewStage = 0,
    this.supportNeeded = 0,
    this.lastObservedAt,
    this.dueAt,
  });

  final int independentCorrect, assistedCorrect, incorrect;
  final int independentStreak, reviewStage, supportNeeded;
  final DateTime? lastObservedAt, dueAt;
  int get attempts => independentCorrect + assistedCorrect + incorrect;
  SkillConfidence get confidence => attempts == 0
      ? SkillConfidence.unseen
      : reviewStage >= 3
          ? SkillConfidence.spacedEvidence
          : independentStreak >= 3
              ? SkillConfidence.provisional
              : SkillConfidence.developing;
}

/// A read-only projection, not a durable receipt consumer. Callers must supply
/// committed attempts after repository expiry/learner-incarnation checks.
final class SkillMasteryProjector {
  const SkillMasteryProjector();

  Map<SkillTarget, SkillMastery> project({
    required String learnerId,
    required Iterable<SkillTarget> targets,
    required Iterable<LearningAttempt> attempts,
    required DateTime now,
  }) {
    if (!now.isUtc) throw ArgumentError('Expected a UTC clock');
    final allowed = targets.toSet();
    final unique = <String, LearningAttempt>{};
    for (final attempt in attempts) {
      if (attempt.learnerId != learnerId ||
          attempt.occurredAt.isAfter(now) ||
          !allowed.contains(SkillTarget(attempt.skill, attempt.item))) {
        continue;
      }
      final previous = unique[attempt.id];
      if (previous != null && !previous.sameEvidence(attempt)) {
        throw StateError('Conflicting committed attempt ID');
      }
      unique[attempt.id] = attempt;
    }
    final ordered = unique.values.toList()
      ..sort((a, b) {
        var comparison = a.occurredAt.compareTo(b.occurredAt);
        if (comparison == 0) comparison = a.sequence.compareTo(b.sequence);
        return comparison == 0 ? a.id.compareTo(b.id) : comparison;
      });
    final result = {for (final target in allowed) target: const SkillMastery()};
    final successfulPrompts = <(SkillTarget, String, String)>{};
    final reviewedSessions = <(SkillTarget, String)>{};
    final supportPrompts = <(SkillTarget, String, String)>{};
    final recentSupport = <SkillTarget, Set<(String, String)>>{};
    for (final attempt in ordered) {
      final key = SkillTarget(attempt.skill, attempt.item);
      final state = result[key]!;
      final prompt = (key, attempt.sessionId, attempt.promptId);
      // Retries cannot masquerade as first independent answers, even if a
      // malformed producer omitted the assistance flag.
      final independent = attempt.result.independentlyCorrect &&
          attempt.attemptNumber == 1 &&
          !supportPrompts.contains(prompt);
      final freshSuccess = independent && successfulPrompts.add(prompt);
      final needsSupport = !attempt.result.correct || !independent;
      if (needsSupport) supportPrompts.add(prompt);
      final recent = recentSupport.putIfAbsent(key, () => {});
      if (freshSuccess) {
        recent.clear();
      } else if (needsSupport) {
        recent.add((attempt.sessionId, attempt.promptId));
      }
      final canReview = freshSuccess &&
          !reviewedSessions.contains((key, attempt.sessionId)) &&
          (state.dueAt == null || !attempt.occurredAt.isBefore(state.dueAt!));
      var stage = state.reviewStage;
      var due = state.dueAt;
      if (needsSupport) {
        stage = 0;
        due = attempt.occurredAt.add(const Duration(minutes: 10));
      } else if (canReview) {
        reviewedSessions.add((key, attempt.sessionId));
        stage = (stage + 1).clamp(1, 5);
        due = attempt.occurredAt
            .add(Duration(days: [1, 3, 7, 14, 30][stage - 1]));
      }
      result[key] = SkillMastery(
        independentCorrect: state.independentCorrect + (independent ? 1 : 0),
        assistedCorrect: state.assistedCorrect +
            (attempt.result.correct && !independent ? 1 : 0),
        incorrect: state.incorrect + (!attempt.result.correct ? 1 : 0),
        independentStreak:
            needsSupport ? 0 : state.independentStreak + (freshSuccess ? 1 : 0),
        reviewStage: stage,
        supportNeeded: recent.length,
        lastObservedAt: attempt.occurredAt,
        dueAt: due,
      );
    }
    return Map.unmodifiable(result);
  }
}
