import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/evidence_fixture.dart';

void main() {
  test('activity identities describe only the existing observed skills', () {
    final skills = {
      LearningActivityKind.detective: LearningSkill.visualMatching,
      LearningActivityKind.personalizedPractice: LearningSkill.visualMatching,
      LearningActivityKind.familyTrain: LearningSkill.familyOrderSequencing,
      LearningActivityKind.wordBuilder: LearningSkill.wordTileSequencing,
      LearningActivityKind.exploration: null,
    };
    for (final entry in skills.entries) {
      final activity = LearningActivity(entry.key);
      expect(activity.skill, entry.value);
      expect(LearningActivity.fromJson(activity.toJson()), activity);
    }
  });

  test('observed correctness and support classify independently', () {
    for (final correct in [false, true]) {
      for (final hint in [false, true]) {
        for (final retry in [false, true]) {
          final support =
              AssistanceState(hintUsed: hint, priorIncorrect: retry);
          final result =
              AssessmentResult.evaluate(correct: correct, support: support);
          expect(result.independentlyCorrect, correct && !hint && !retry);
          expect(result.assistance, support.level);
          expect(AssessmentResult.fromJson(result.toJson()), result);
        }
      }
    }
  });

  test('session and attempt schema round trips preserve bound identity', () {
    final session = evidenceSession(planned: 2);
    expect(
        LearningSession.fromJson(session.toJson()).toJson(), session.toJson());
    final attempt = evidenceAttempt();
    expect(LearningAttempt.fromJson(attempt.toJson()).sameEvidence(attempt),
        isTrue);
    expect(attempt.item, evidenceItem);
    expect(attempt.skill, LearningSkill.visualMatching);
  });

  test('timestamps use UTC milliseconds without judging time or speed', () {
    final input = {
      ...evidenceAttempt().toJson(),
      'occurredAtMs':
          evidenceTime.subtract(const Duration(days: 2)).millisecondsSinceEpoch
    };
    final earlier = LearningAttempt.fromJson(input);
    expect(earlier.occurredAt.isBefore(evidenceSession().startedAt), isTrue);
    final microsecondTime = DateTime.utc(2026, 1, 1, 12, 0, 0, 0, 123);
    final precise = LearningAttempt(
        id: 'micro',
        sessionId: 'session-1',
        learnerId: 'learnerA',
        activity: evidenceActivity,
        promptId: 'prompt-1',
        item: evidenceItem,
        attemptNumber: 1,
        sequence: 1,
        occurredAt: microsecondTime,
        result: AssessmentResult.evaluate(
            correct: true, support: const AssistanceState()));
    expect(precise.occurredAt.microsecond, 0);
    expect(LearningAttempt.fromJson(precise.toJson()).sameEvidence(precise),
        isTrue);
    expect(
        () => LearningSession(
            id: 'local',
            learnerId: 'learnerA',
            activity: evidenceActivity,
            curriculumVersion: 'fidel-core-1',
            startedAt: DateTime(2026),
            plannedItemCount: 1),
        throwsFormatException);
  });

  test('unknown fields, versions, skills and malformed IDs fail closed', () {
    final baseline = evidenceAttempt().toJson();
    for (final invalid in [
      {...baseline, 'schemaVersion': 2},
      {...baseline, 'nickname': 'not collected'},
      {...baseline, 'selectedAnswer': 'not retained'},
      {...baseline, 'learnerId': '../learner'},
      {...baseline, 'attemptNumber': 0},
      {...baseline, 'sequence': 1.5},
      {...baseline, 'occurredAtMs': 8640000000000001},
      {...baseline, 'skill': 'readingProficiency'},
      {...baseline}..remove('result'),
    ]) {
      expect(() => LearningAttempt.fromJson(invalid), throwsFormatException);
    }
    expect(baseline.keys, isNot(contains('selectedAnswer')));
    expect(baseline.keys, isNot(contains('recording')));
  });

  test('exploration and non-glyph references cannot produce assessed attempts',
      () {
    expect(
        () => LearningSession(
            id: 'explore',
            learnerId: 'learnerA',
            activity: const LearningActivity(LearningActivityKind.exploration),
            curriculumVersion: 'fidel-core-1',
            startedAt: evidenceTime,
            plannedItemCount: 1),
        throwsFormatException);
    expect(
        () => evidenceAttempt(
            item: const CurriculumItemReference(
                curriculumVersion: 'fidel-core-1',
                kind: CurriculumItemKind.family,
                itemId: 'fidel.family.u1200')),
        throwsFormatException);
    final json = evidenceAttempt().toJson();
    final activity = const LearningActivity(LearningActivityKind.exploration);
    expect(
        () =>
            LearningAttempt.fromJson({...json, 'activity': activity.toJson()}),
        throwsFormatException);
  });

  test(
      'structural and rules versions require exact String tags, including nested records',
      () {
    final attempt = evidenceAttempt().toJson();
    final activity = evidenceActivity.toJson();
    final result = evidenceAttempt().result.toJson();
    final completion = SessionCompletion(
            id: 'finish',
            sessionId: 'session-1',
            learnerId: 'learnerA',
            completedAt: evidenceTime,
            plannedItemCount: 1,
            completedItemCount: 1,
            attemptCount: 1,
            incorrectCount: 0,
            independentCorrectCount: 1,
            assistedCorrectCount: 0)
        .toJson();
    for (final version in <Object>[1, 1.0, true, '01', '2']) {
      expect(
          () => LearningActivity.fromJson(
              {...activity, 'schemaVersion': version}),
          throwsFormatException);
      expect(
          () =>
              LearningActivity.fromJson({...activity, 'rulesVersion': version}),
          throwsFormatException);
      expect(
          () => LearningSession.fromJson(
              {...evidenceSession().toJson(), 'schemaVersion': version}),
          throwsFormatException);
      expect(
          () =>
              LearningAttempt.fromJson({...attempt, 'schemaVersion': version}),
          throwsFormatException);
      expect(
          () =>
              AssessmentResult.fromJson({...result, 'schemaVersion': version}),
          throwsFormatException);
      expect(
          () => SessionCompletion.fromJson(
              {...completion, 'schemaVersion': version}),
          throwsFormatException);
      expect(
          () => LearningAttempt.fromJson({
                ...attempt,
                'activity': {...activity, 'rulesVersion': version}
              }),
          throwsFormatException);
      expect(
          () => LearningAttempt.fromJson({
                ...attempt,
                'result': {...result, 'schemaVersion': version}
              }),
          throwsFormatException);
      expect(
          () => LearningAttempt.fromJson({
                ...attempt,
                'item': {...evidenceItem.toJson(), 'schemaVersion': version}
              }),
          throwsFormatException);
    }
    expect(
        () => LearningSession.fromJson(
            {...evidenceSession().toJson(), 'curriculumVersion': 'Fidel:V1'}),
        throwsFormatException);
  });

  test('count codecs accept integral values consistently within JS-safe bounds',
      () {
    final session = LearningSession.fromJson({
      ...evidenceSession().toJson(),
      'plannedItemCount': 1.0,
      'revision': 2.0,
      'startedAtMs': evidenceTime.millisecondsSinceEpoch.toDouble()
    });
    expect(session.plannedItemCount, 1);
    expect(session.revision, 2);
    final attempt = LearningAttempt.fromJson(
        {...evidenceAttempt().toJson(), 'attemptNumber': 1.0, 'sequence': 1.0});
    expect(attempt.attemptNumber, 1);
    expect(attempt.sequence, 1);
    for (final invalid in <Object>[
      double.nan,
      double.infinity,
      double.negativeInfinity,
      1.5,
      9007199254740992,
      -1,
      true,
      '1'
    ]) {
      expect(
          () => LearningAttempt.fromJson(
              {...evidenceAttempt().toJson(), 'attemptNumber': invalid}),
          throwsFormatException);
      expect(
          () => LearningSession.fromJson(
              {...evidenceSession().toJson(), 'revision': invalid}),
          throwsFormatException);
    }
    final maximum = LearningSession.fromJson(
        {...evidenceSession().toJson(), 'revision': 9007199254740991});
    expect(maximum.revision, 9007199254740991);
    expect(maximum.advance, throwsFormatException);
    expect(maximum.revision, 9007199254740991);
  });

  test('timestamp codecs reject fractional, nonfinite and out-of-range values',
      () {
    for (final milliseconds in <num>[
      -1.0,
      0,
      1.0,
      8640000000000000,
      -8640000000000000
    ]) {
      final decoded = LearningAttempt.fromJson(
          {...evidenceAttempt().toJson(), 'occurredAtMs': milliseconds});
      expect(decoded.occurredAt.millisecondsSinceEpoch, milliseconds.toInt());
      expect(decoded.occurredAt.isUtc, isTrue);
    }
    for (final invalid in <Object>[
      1.5,
      double.nan,
      double.infinity,
      double.negativeInfinity,
      8640000000000001,
      -8640000000000001,
      true,
      '1'
    ]) {
      expect(
          () => LearningAttempt.fromJson(
              {...evidenceAttempt().toJson(), 'occurredAtMs': invalid}),
          throwsFormatException);
    }
  });

  test('completion counts are consistent and never imply a mastery threshold',
      () {
    final completion = SessionCompletion(
        id: 'finish-1',
        sessionId: 'session-1',
        learnerId: 'learnerA',
        completedAt: evidenceTime,
        plannedItemCount: 2,
        completedItemCount: 2,
        attemptCount: 3,
        incorrectCount: 1,
        independentCorrectCount: 1,
        assistedCorrectCount: 1);
    expect(SessionCompletion.fromJson(completion.toJson()).toJson(),
        completion.toJson());
    for (final invalid in [
      {...completion.toJson(), 'completedItemCount': 1},
      {...completion.toJson(), 'attemptCount': 2},
      {...completion.toJson(), 'independentCorrectCount': 2},
      {...completion.toJson(), 'schemaVersion': 2},
    ]) {
      expect(() => SessionCompletion.fromJson(invalid), throwsFormatException);
    }
    expect(completion.toJson().keys, isNot(contains('mastered')));
  });
}
