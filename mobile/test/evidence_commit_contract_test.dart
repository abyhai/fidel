import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/learning/evidence_commit_contract.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/evidence_fixture.dart';

void main() {
  test('an exact replay returns its receipt without adding evidence', () {
    final first =
        EvidenceCommitContract(evidenceSession()).accept(evidenceAttempt());
    expect(first.replayed, isFalse);
    final replay =
        first.next.accept(LearningAttempt.fromJson(evidenceAttempt().toJson()));
    expect(replay.replayed, isTrue);
    expect(replay.next, same(first.next));
    expect(replay.next.attempts, hasLength(1));
    expect(replay.receipt.attempt.result.correct, isFalse);
  });

  test('reusing an ID with changed evidence is a conflict', () {
    final attempt = evidenceAttempt();
    final ledger =
        EvidenceCommitContract(evidenceSession()).accept(attempt).next;
    for (final change in [
      {'learnerId': 'learnerB'},
      {'sequence': 2},
      {
        'occurredAtMs':
            evidenceTime.add(const Duration(seconds: 1)).millisecondsSinceEpoch
      },
      {
        'result': AssessmentResult.evaluate(
                correct: true, support: const AssistanceState())
            .toJson()
      },
    ]) {
      final changed =
          LearningAttempt.fromJson({...attempt.toJson(), ...change});
      expect(() => ledger.accept(changed), throwsA(isA<EvidenceConflict>()));
    }
    expect(ledger.attempts.single.sameEvidence(attempt), isTrue);
  });

  test('session, learner, activity and curriculum cannot be reassigned', () {
    final ledger = EvidenceCommitContract(evidenceSession());
    final baseline = evidenceAttempt().toJson();
    for (final change in [
      {'sessionId': 'other-session'},
      {'learnerId': 'learnerB'},
      {
        'activity':
            const LearningActivity(LearningActivityKind.familyTrain).toJson(),
        'skill': LearningSkill.familyOrderSequencing.name
      },
      {
        'item': const CurriculumItemReference(
                curriculumVersion: 'fidel-core-2',
                kind: CurriculumItemKind.glyph,
                itemId: 'fidel.glyph.u1200')
            .toJson()
      },
    ]) {
      expect(
          () =>
              ledger.accept(LearningAttempt.fromJson({...baseline, ...change})),
          throwsA(isA<EvidenceConflict>()));
    }
    expect(ledger.attempts, isEmpty);
  });

  test('wrong attempts remain and a corrected retry is assisted exactly once',
      () {
    final wrong = evidenceAttempt();
    var ledger = EvidenceCommitContract(evidenceSession()).accept(wrong).next;
    final correct = evidenceAttempt(
        id: 'attempt-2',
        sequence: 2,
        number: 2,
        correct: true,
        support: const AssistanceState(priorIncorrect: true));
    ledger = ledger.accept(correct).next;
    expect(ledger.attempts.map((attempt) => attempt.result.correct),
        [false, true]);
    expect(ledger.attempts.last.result.independentlyCorrect, isFalse);
    expect(ledger.completedPromptIds, {'prompt-1'});
    expect(ledger.accept(wrong).replayed, isTrue);
    expect(ledger.accept(correct).next.attempts, hasLength(2));
  });

  test('stale ordinals, gaps, changed prompts and extra completions fail', () {
    final ledger = EvidenceCommitContract(evidenceSession(planned: 2))
        .accept(evidenceAttempt())
        .next;
    for (final invalid in [
      evidenceAttempt(id: 'gap', sequence: 3, number: 2),
      evidenceAttempt(id: 'ordinal', sequence: 2, number: 1),
      evidenceAttempt(
          id: 'changed', sequence: 2, number: 2, item: otherEvidenceItem),
      evidenceAttempt(id: 'skipped-prompt', sequence: 2, prompt: 'prompt-2'),
      evidenceAttempt(
          id: 'unassisted-retry', sequence: 2, number: 2, correct: true),
    ]) {
      expect(() => ledger.accept(invalid), throwsA(isA<EvidenceConflict>()));
    }
    final finished = EvidenceCommitContract(evidenceSession())
        .accept(evidenceAttempt(correct: true))
        .next;
    expect(
        () => finished.accept(evidenceAttempt(
            id: 'extra', sequence: 2, prompt: 'prompt-2', correct: true)),
        throwsA(isA<EvidenceConflict>()));
    expect(() => ledger.attempts.clear(), throwsUnsupportedError);
    expect(() => finished.completedPromptIds.clear(), throwsUnsupportedError);
  });

  test('later retries cannot forget a hint already observed for the prompt',
      () {
    final ledger = EvidenceCommitContract(evidenceSession())
        .accept(evidenceAttempt(support: const AssistanceState(hintUsed: true)))
        .next;
    expect(
        () => ledger.accept(evidenceAttempt(
            id: 'drops-hint',
            sequence: 2,
            number: 2,
            correct: true,
            support: const AssistanceState(priorIncorrect: true))),
        throwsA(isA<EvidenceConflict>()));
    final saved = ledger.accept(evidenceAttempt(
        id: 'keeps-hint',
        sequence: 2,
        number: 2,
        correct: true,
        support: const AssistanceState(hintUsed: true, priorIncorrect: true)));
    expect(saved.next.attempts.last.result.assistance,
        AssistanceLevel.hintAndRetry);
  });
}
