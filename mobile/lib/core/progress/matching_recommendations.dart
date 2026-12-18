import '../curriculum/fidel_catalog.dart';
import '../games/framework/game_configuration.dart';
import '../games/framework/seeded_game_random.dart';
import '../learning/durable_evidence.dart';
import '../learning/learning_evidence.dart';
import '../profiles/child_profile.dart';
import 'adaptive_plan.dart';
import 'adaptive_policy.dart';
import 'skill_mastery.dart';

/// Suggests visual practice, never certifies recognition/reading ability.
AdaptivePlan matchingRecommendations(
        LearnerEvidenceSummary summary, AgeBand ageBand, DateTime now,
        {AdaptivePolicy? policy}) =>
    AdaptivePlanner(
      clock: () => now.toUtc(),
      random: SeededGameRandom(now.toUtc().millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay %
          2147483646),
    ).build(
      learnerId: summary.learnerId,
      ageBand: ageBand,
      candidates: FidelCatalog.families.expand((family) => family.orders).map(
          (glyph) => (policy ?? bundledAdaptivePolicy).candidate(SkillTarget(
              LearningSkill.visualMatching, gameGlyphReference(glyph)))),
      attempts: const [],
      retainedStates: {
        for (final row in summary.progress.values) row.target: row.state
      },
    );
