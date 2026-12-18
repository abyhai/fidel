import 'package:fidel_kids/core/curriculum/curriculum_metadata.dart';
import 'package:fidel_kids/core/games/matching_game.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/progress/adaptive_policy.dart';
import 'package:fidel_kids/core/progress/matching_recommendations.dart';
import 'package:fidel_kids/core/progress/retained_skill_progress.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'adaptive_learning_test.dart' as fixtures;

void main() {
  test(
      'legacy summary migration preserves totals without invented target history',
      () {
    final legacy = {
      'schemaVersion': '1',
      'profileId': 'learner',
      'activities': <Object>[]
    };
    final summary = LearnerEvidenceSummary.fromJson(legacy);
    expect(summary.progress, isEmpty);
    expect(summary.toJson()['schemaVersion'], '2');
    expect(
        () => LearnerEvidenceSummary.fromJson(
            {...summary.toJson(), 'schemaVersion': '3'}),
        throwsFormatException);
    expect(() => LearnerEvidenceSummary.fromJson({...legacy, 'progress': []}),
        throwsFormatException);
  });
  test(
      'retained wire rejects corrupt versions, counters and incomplete timestamps',
      () {
    final row = RetainedSkillProgress(target: fixtures.matching)
        .record(fixtures.attempt(1));
    expect(RetainedSkillProgress.fromJson(row.toJson()).toJson(), row.toJson());
    for (final changed in [
      {'stage': 6},
      {'streak': 2},
      {'support': 2},
      {'independentCorrect': double.infinity},
      {'observedMs': null},
      {'rulesVersion': 'unknown'},
      {'extra': 1},
      {'reviewSession': null},
    ]) {
      expect(
          () => RetainedSkillProgress.fromJson({...row.toJson(), ...changed}),
          throwsFormatException);
    }
  });
  test(
      'retained counters and latest cursors preserve prompt support boundaries',
      () {
    var row = RetainedSkillProgress(target: fixtures.matching);
    row = row.record(fixtures.attempt(1, correct: false, prompt: 'same'));
    row = row.record(
        fixtures.attempt(2, correct: false, prompt: 'same', attemptNumber: 2));
    expect(row.state.supportNeeded, 1);
    row = row.record(fixtures.attempt(3, correct: false));
    expect(row.state.supportNeeded, 2);
    row = row.record(fixtures.attempt(4,
        session: 'recovery', at: fixtures.start.add(const Duration(days: 1))));
    expect(row.state.supportNeeded, 0);
    expect(row.state.incorrect, 3);
    expect(row.state.reviewStage, 1);
  });
  test('daily matching plans use retained state after old detail is absent',
      () {
    final row = RetainedSkillProgress(target: fixtures.matching)
        .record(fixtures.attempt(1, correct: false));
    final summary = LearnerEvidenceSummary(learnerId: 'learner', progress: [
      row
    ], activities: [
      EvidenceActivitySummary(
          learnerId: 'learner',
          activity: fixtures.attempt(1).activity,
          attempts: 1,
          incorrect: 1),
    ]);
    expect(() => LearnerEvidenceSummary(learnerId: 'learner', progress: [row]),
        throwsFormatException);
    final plan = matchingRecommendations(
        summary, AgeBand.toddler, fixtures.start.add(const Duration(days: 91)));
    expect(plan.recommendations.first.target, fixtures.matching);
    expect(plan.recommendations.length, 3);
    expect(
        matchingRecommendations(summary, AgeBand.toddler, plan.generatedAt)
            .recommendations
            .map((r) => r.target),
        plan.recommendations.map((r) => r.target));
  });
  test(
      'review gate rejects missing review and disables draft pairs/prerequisites',
      () {
    CurriculumReviewMetadata review(CurriculumReviewStatus status,
            {bool evidence = false}) =>
        CurriculumReviewMetadata(
            status: status,
            provenance: const [
              CurriculumProvenance(
                  sourceId: 'synthetic',
                  sourceReference: 'test-only',
                  sourceRevision: '1')
            ],
            reviewEvidence: evidence
                ? [
                    CurriculumReviewEvidence(
                        evidenceId: 'test',
                        reviewerId: 'fixture',
                        evidenceReference: 'test-only',
                        contentVersion: 'test.1',
                        reviewedAt: fixtures.start)
                  ]
                : []);
    final draft = AdaptivePolicy(
        version: 'test.1',
        review: review(CurriculumReviewStatus.draft),
        prerequisites: {
          fixtures.train: [fixtures.matching]
        },
        confusionPairs: {
          'ሀ': ['ለ']
        });
    expect(draft.activeConfusions, isEmpty);
    expect(draft.candidate(fixtures.train).prerequisites, isEmpty);
    expect(
        () => AdaptivePolicy(
            version: 'test.1', review: review(CurriculumReviewStatus.approved)),
        throwsFormatException);
    final approved = AdaptivePolicy(
        version: 'test.1',
        review: review(CurriculumReviewStatus.approved, evidence: true),
        prerequisites: {
          fixtures.train: [fixtures.matching]
        },
        confusionPairs: {
          'ሀ': ['ለ']
        });
    expect(
        approved.candidate(fixtures.train).prerequisites, [fixtures.matching]);
    final question = MatchingQuestion.generate(SeededGameRandom(2),
        choiceCount: 2,
        reviewTarget: 'ሀ',
        confusionChoices: approved.activeConfusions);
    expect(question.choices.toSet(), {'ሀ', 'ለ'});
    expect(bundledAdaptivePolicy.activeConfusions, isEmpty);
  });
}
