import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/progress/adventure_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'durable_evidence_test.dart' as fixtures;

AdventureRewards rewards(LearnerEvidenceSummary summary) => AdventureRewards({
      for (final row in summary.activities.values)
        row.activity.kind: row.completedSessions
    });

void main() {
  test(
      'only committed finish earns a star and receipt replay earns nothing extra',
      () {
    var summary = LearnerEvidenceSummary(learnerId: 'learnerA');
    var state = fixtures.fresh();
    void apply(DurableEvidenceCommand command) {
      final result = reduceEvidenceCommand(state, command);
      summary = summary.record(result);
      state = result.next;
    }

    apply(fixtures.begin(state));
    apply(fixtures.hint(state));
    apply(fixtures.answer(state, false));
    apply(fixtures.answer(state, true));
    expect(rewards(summary).stars, 0);
    expect(summary.adventure.completed, isEmpty);
    final finish = fixtures.finish(state);
    apply(finish);
    expect(rewards(summary).stars, 1);
    expect(rewards(summary).badges, ['first-adventure']);
    expect(
        summary.adventure
            .count(LearningActivityKind.personalizedPractice, fixtures.instant),
        1);
    final saved = summary.toJson();
    apply(finish);
    expect(summary.toJson(), saved);
    expect(summary.activities.values.single.assistedCorrect, 1);
  });
  test('abandoned completed prompts do not manufacture activity rewards', () {
    var state = fixtures.fresh();
    var summary = LearnerEvidenceSummary(learnerId: 'learnerA');
    for (final make in [
      fixtures.begin,
      (DurableEvidenceSession s) => fixtures.answer(s, true),
      (DurableEvidenceSession s) => DurableEvidenceCommand.abandon(
          sessionId: s.session.id, expectedRevision: s.session.revision)
    ]) {
      final result = reduceEvidenceCommand(state, make(state));
      state = result.next;
      summary = summary.record(result);
    }
    expect(rewards(summary).stars, 0);
    expect(summary.adventure.completed, isEmpty);
  });
  test('milestones and badges use real persisted totals, without skill claims',
      () {
    for (final n in [0, 1, 2, 3, 4, 5, 9, 10, 11]) {
      final state =
          AdventureRewards({LearningActivityKind.personalizedPractice: n});
      expect(state.stars, n);
      expect(state.collectibles.length,
          AdventureRewards.thresholds.where((t) => n >= t).length);
      expect(state.badges.contains('returning-explorer'), n >= 10);
      expect(() => state.collectibles.clear(), throwsUnsupportedError);
    }
    final state = AdventureRewards({
      LearningActivityKind.detective: 1,
      LearningActivityKind.familyTrain: 1,
      LearningActivityKind.wordBuilder: 1
    });
    expect(state.visitedWorlds, 3);
    expect(state.badges, contains('three-world-explorer'));
    expect(() => state.completions.clear(), throwsUnsupportedError);
  });
  test(
      'age quests are optional bounded completion goals and replay stays available',
      () {
    final day = AdventureDayProgress(
        day: AdventureDayProgress.utcDay(fixtures.instant),
        completed: {LearningActivityKind.personalizedPractice: 2});
    for (final age in AgeBand.values) {
      final quests = AdventureRewards.quests(age, day, fixtures.instant);
      expect(quests.length, age.index + 1);
      expect(quests.first.completed, isTrue);
      expect(quests.map((q) => q.activity).toSet().length, quests.length);
    }
    final tomorrow = AdventureRewards.quests(
        AgeBand.toddler, day, fixtures.instant.add(const Duration(days: 1)));
    expect(tomorrow.single.completed, isFalse);
    expect(day.completed.values.single, 2);
  });
  test(
      'UTC rollover resets only daily counts and backwards clock cannot rewind them',
      () {
    final completion = SessionCompletion(
        id: 'done',
        sessionId: 'session',
        learnerId: 'learnerA',
        completedAt: fixtures.instant,
        plannedItemCount: 1,
        completedItemCount: 1,
        attemptCount: 1,
        incorrectCount: 0,
        independentCorrectCount: 1,
        assistedCorrectCount: 0);
    const activity =
        LearningActivity(LearningActivityKind.personalizedPractice);
    var day = AdventureDayProgress().record(completion, activity);
    final saved = day.toJson();
    final later = AdventureDayProgress(
        day: day.day! + 1, completed: {LearningActivityKind.familyTrain: 1});
    expect(later.record(completion, activity), same(later));
    day = AdventureDayProgress.fromJson(saved);
    expect(day.count(activity.kind, fixtures.instant), 1);
    expect(
        day.count(
            activity.kind, fixtures.instant.add(const Duration(days: 30))),
        0);
    expect(day.toJson(), saved);
  });
  test(
      'legacy summary versions preserve real awards but invent no dated quests',
      () {
    final activity = EvidenceActivitySummary(
        learnerId: 'learnerA',
        activity: const LearningActivity(LearningActivityKind.detective),
        attempts: 3,
        independentCorrect: 3,
        completedSessions: 3);
    for (final version in ['1', '2']) {
      final summary = LearnerEvidenceSummary.fromJson({
        'schemaVersion': version,
        'profileId': 'learnerA',
        'activities': [activity.toJson()],
        if (version == '2') 'progress': []
      });
      expect(rewards(summary).stars, 3);
      expect(summary.adventure.completed, isEmpty);
      expect(summary.toJson()['schemaVersion'], '3');
      expect(LearnerEvidenceSummary.fromJson(summary.toJson()).toJson(),
          summary.toJson());
    }
  });
  test(
      'daily codecs reject malformed data, future versions and impossible awards',
      () {
    final valid = AdventureDayProgress().toJson();
    for (final invalid in [
      {...valid, 'schemaVersion': '2'},
      {...valid, 'day': 1.2},
      {...valid, 'extra': true},
      {
        ...valid,
        'day': 1,
        'completed': {'unknown': 1}
      },
      {
        ...valid,
        'day': null,
        'completed': {'detective': 1}
      },
      {
        ...valid,
        'day': 1,
        'completed': {'exploration': 1}
      },
      {
        ...valid,
        'day': 1,
        'completed': {'detective': double.infinity}
      },
    ]) {
      expect(
          () => AdventureDayProgress.fromJson(invalid), throwsFormatException);
    }
    expect(
        () => LearnerEvidenceSummary(
            learnerId: 'learnerA',
            adventure: AdventureDayProgress(
                day: 1, completed: {LearningActivityKind.detective: 1})),
        throwsFormatException);
    expect(() => AdventureRewards({LearningActivityKind.exploration: 1}),
        throwsFormatException);
  });
}
