import 'package:fidel_kids/core/learning/evidence_commit_contract.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/learning/learning_lifecycle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/evidence_fixture.dart';

LearningSessionLifecycle _start({int planned = 1}) =>
    LearningSessionLifecycle.start(evidenceSession(planned: planned))
        .beginPrompt(promptId: 'prompt-1', item: evidenceItem);
LearningSessionLifecycle _ack(LearningSessionLifecycle flow) =>
    flow.acknowledge(AttemptCommitReceipt(flow.retryPending()));

void main() {
  test('a failed wrong submission stays pending and cannot be skipped', () {
    var flow = _start()
        .observe(attemptId: 'wrong', correct: false, occurredAt: evidenceTime);
    final pending = flow.retryPending();
    expect(pending.result.correct, isFalse);
    expect(flow.support.level, AssistanceLevel.retry);
    expect(flow.commits.attempts, isEmpty);
    expect(flow.promptResolved, isFalse);
    expect(flow.retryPending(), same(pending));
    expect(
        () => flow.observe(
            attemptId: 'new-answer', correct: true, occurredAt: evidenceTime),
        throwsStateError);
    expect(() => flow.useHint(), throwsStateError);
    expect(() => flow.beginPrompt(promptId: 'skip', item: otherEvidenceItem),
        throwsStateError);
    flow = _ack(flow);
    expect(flow.commits.attempts, hasLength(1));
    expect(flow.promptResolved, isFalse);
    flow = flow.observe(
        attemptId: 'correct', correct: true, occurredAt: evidenceTime);
    expect(flow.retryPending().attemptNumber, 2);
    expect(flow.retryPending().result.assistance, AssistanceLevel.retry);
    flow = _ack(flow);
    expect(flow.promptResolved, isTrue);
    flow = flow.finish(completionId: 'finish', completedAt: evidenceTime);
    expect(flow.completion!.attemptCount, 2);
    expect(flow.completion!.incorrectCount, 1);
    expect(flow.completion!.assistedCorrectCount, 1);
    expect(flow.completion!.independentCorrectCount, 0);
  });

  test('transport retry of a correct answer stays independent and commits once',
      () {
    var flow = _start()
        .observe(attemptId: 'correct', correct: true, occurredAt: evidenceTime);
    final receipt = AttemptCommitReceipt(flow.retryPending());
    expect(flow.retryPending().result.independentlyCorrect, isTrue);
    expect(flow.retryPending().sequence, 1);
    expect(flow.retryPending().attemptNumber, 1);
    flow = flow.pause().resume();
    expect(flow.retryPending(), same(receipt.attempt));
    flow = flow.acknowledge(receipt);
    expect(flow.acknowledge(receipt), same(flow));
    expect(flow.commits.attempts, hasLength(1));
    expect(flow.commits.attempts.single.result.independentlyCorrect, isTrue);
  });

  test('hint and wrong-choice support combine and reset only at the next item',
      () {
    var flow = _start(planned: 2).useHint();
    flow = _ack(flow.observe(
        attemptId: 'wrong', correct: false, occurredAt: evidenceTime));
    expect(flow.support.level, AssistanceLevel.hintAndRetry);
    flow = _ack(flow.observe(
        attemptId: 'correct', correct: true, occurredAt: evidenceTime));
    expect(flow.commits.attempts.last.result.assistance,
        AssistanceLevel.hintAndRetry);
    flow = flow.beginPrompt(promptId: 'prompt-2', item: otherEvidenceItem);
    expect(flow.support.level, AssistanceLevel.none);
    flow = _ack(flow.observe(
        attemptId: 'next', correct: true, occurredAt: evidenceTime));
    expect(flow.commits.attempts.last.result.independentlyCorrect, isTrue);
    expect(
        flow
            .finish(completionId: 'finish', completedAt: evidenceTime)
            .completion!
            .independentCorrectCount,
        1);
  });

  test('pauses and interruptions preserve binding and never imply completion',
      () {
    final pending = _start()
        .observe(attemptId: 'one', correct: true, occurredAt: evidenceTime);
    final paused = pending.pause();
    expect(
        () => paused.observe(
            attemptId: 'two', correct: true, occurredAt: evidenceTime),
        throwsStateError);
    final interrupted = paused.interrupt();
    expect(interrupted.session.status, LearningSessionStatus.interrupted);
    expect(interrupted.session.id, pending.session.id);
    expect(interrupted.session.learnerId, 'learnerA');
    expect(interrupted.retryPending(), same(pending.retryPending()));
    expect(interrupted.completion, isNull);
    expect(interrupted.commits.attempts, isEmpty);
    expect(() => interrupted.abandon(), throwsStateError);
    expect(_ack(interrupted).resume().promptResolved, isTrue);
  });

  test('a receipt for another learner cannot acknowledge the pending attempt',
      () {
    final flow = _start()
        .observe(attemptId: 'one', correct: true, occurredAt: evidenceTime);
    final changed = LearningAttempt.fromJson({
      ...flow.retryPending().toJson(),
      'learnerId': 'learnerB',
    });
    expect(() => flow.acknowledge(AttemptCommitReceipt(changed)),
        throwsA(isA<EvidenceConflict>()));
    expect(flow.commits.attempts, isEmpty);
    expect(flow.session.learnerId, 'learnerA');
    expect(flow.pending, isNotNull);
  });

  test('completion is derived, idempotent and terminal', () {
    var flow = _start();
    expect(() => flow.finish(completionId: 'early', completedAt: evidenceTime),
        throwsStateError);
    flow =
        flow.observe(attemptId: 'one', correct: true, occurredAt: evidenceTime);
    expect(
        () => flow.finish(completionId: 'pending', completedAt: evidenceTime),
        throwsStateError);
    final receipt = AttemptCommitReceipt(flow.retryPending());
    flow = flow
        .acknowledge(receipt)
        .finish(completionId: 'finish', completedAt: evidenceTime);
    expect(flow.session.status, LearningSessionStatus.completed);
    expect(flow.completion!.completedItemCount, 1);
    expect(flow.completion!.attemptCount, 1);
    expect(flow.finish(completionId: 'finish', completedAt: evidenceTime),
        same(flow));
    expect(flow.acknowledge(receipt), same(flow));
    expect(
        () => flow.finish(completionId: 'different', completedAt: evidenceTime),
        throwsA(isA<EvidenceConflict>()));
    expect(() => flow.beginPrompt(promptId: 'extra', item: evidenceItem),
        throwsStateError);
    expect(() => flow.resume(), throwsStateError);
  });

  test('abandonment is distinct from completing a learning session', () {
    final flow = _start().abandon();
    expect(flow.session.status, LearningSessionStatus.abandoned);
    expect(flow.completion, isNull);
    expect(flow.commits.attempts, isEmpty);
    expect(
        () => flow.observe(
            attemptId: 'one', correct: true, occurredAt: evidenceTime),
        throwsStateError);
    expect(
        () => flow.finish(
            completionId: 'not-complete', completedAt: evidenceTime),
        throwsStateError);
  });
}
