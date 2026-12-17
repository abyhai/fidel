import '../curriculum/curriculum_reference.dart';
import 'evidence_commit_contract.dart';
import 'learning_evidence.dart';

/// Pure session state only. The app and storage adapters do not instantiate it.
/// Observations remain pending until an exact assessed receipt is acknowledged;
/// transport retries reuse that object and never become a new child attempt.
final class LearningSessionLifecycle {
  LearningSessionLifecycle._(
      {required this.session,
      required this.commits,
      this.promptId,
      this.item,
      this.support = const AssistanceState(),
      this.pending,
      this.completion});

  factory LearningSessionLifecycle.start(LearningSession session) {
    if (session.status != LearningSessionStatus.active ||
        session.revision != 0) {
      throw StateError('Start requires a new active session');
    }
    return LearningSessionLifecycle._(
        session: session, commits: EvidenceCommitContract(session));
  }

  final LearningSession session;
  final EvidenceCommitContract commits;
  final String? promptId;
  final CurriculumItemReference? item;
  final AssistanceState support;
  final LearningAttempt? pending;
  final SessionCompletion? completion;
  bool get promptResolved =>
      promptId != null && commits.completedPromptIds.contains(promptId);

  void _active() {
    if (session.status != LearningSessionStatus.active) {
      throw StateError('The session is not active');
    }
  }

  void _openPrompt() {
    _active();
    if (promptId == null || item == null || promptResolved) {
      throw StateError('An unresolved prompt is required');
    }
  }

  LearningSessionLifecycle beginPrompt(
      {required String promptId, required CurriculumItemReference item}) {
    _active();
    validateLearningEvidenceId(promptId);
    item.validate();
    if (pending != null ||
        (this.promptId != null && !promptResolved) ||
        commits.attempts.any((attempt) => attempt.promptId == promptId) ||
        commits.completedPromptIds.length >= session.plannedItemCount) {
      throw StateError('The previous prompt must be resolved before a new one');
    }
    if (item.curriculumVersion != session.curriculumVersion ||
        item.kind != CurriculumItemKind.glyph) {
      throw const FormatException(
          'Current activities require a bound glyph reference');
    }
    return LearningSessionLifecycle._(
        session: session.advance(),
        commits: commits,
        promptId: promptId,
        item: item);
  }

  LearningSessionLifecycle useHint() {
    _openPrompt();
    if (pending != null) {
      throw StateError('Resolve the pending submission first');
    }
    return LearningSessionLifecycle._(
        session: session.advance(),
        commits: commits,
        promptId: promptId,
        item: item,
        support: support.afterHint());
  }

  LearningSessionLifecycle observe(
      {required String attemptId,
      required bool correct,
      required DateTime occurredAt}) {
    _openPrompt();
    if (pending != null) {
      throw StateError('Retry the existing pending submission');
    }
    final attempt = LearningAttempt(
      id: attemptId,
      sessionId: session.id,
      learnerId: session.learnerId,
      activity: session.activity,
      promptId: promptId!,
      item: item!,
      attemptNumber:
          commits.attempts.where((entry) => entry.promptId == promptId).length +
              1,
      sequence: commits.nextSequence,
      occurredAt: occurredAt,
      result: AssessmentResult.evaluate(correct: correct, support: support),
    );
    // Observing a wrong choice conservatively latches assistance immediately,
    // even when transport later fails. No evidence or progress is committed yet.
    return LearningSessionLifecycle._(
        session: session.advance(),
        commits: commits,
        promptId: promptId,
        item: item,
        support: correct ? support : support.afterIncorrect(),
        pending: attempt);
  }

  LearningAttempt retryPending() =>
      pending ?? (throw StateError('There is no pending submission to retry'));

  LearningSessionLifecycle acknowledge(AttemptCommitReceipt receipt) {
    final attempt = pending;
    if (attempt == null) {
      final known = commits.attempts
          .where((entry) => entry.id == receipt.attempt.id)
          .firstOrNull;
      if (known != null && known.sameEvidence(receipt.attempt)) return this;
      throw EvidenceConflict('Receipt has no matching pending submission');
    }
    if (!attempt.sameEvidence(receipt.attempt)) {
      throw EvidenceConflict('Receipt differs from the pending submission');
    }
    final decision = commits.accept(receipt.attempt);
    return LearningSessionLifecycle._(
        session: session.advance(),
        commits: decision.next,
        promptId: promptId,
        item: item,
        support: support);
  }

  LearningSessionLifecycle pause() {
    _active();
    return _status(LearningSessionStatus.paused);
  }

  LearningSessionLifecycle interrupt() {
    if (session.terminal) {
      throw StateError('A terminal session cannot be interrupted');
    }
    return _status(LearningSessionStatus.interrupted);
  }

  LearningSessionLifecycle resume() {
    if (session.status != LearningSessionStatus.paused &&
        session.status != LearningSessionStatus.interrupted) {
      throw StateError('Only a paused or interrupted session can resume');
    }
    return _status(LearningSessionStatus.active);
  }

  LearningSessionLifecycle abandon() {
    if (session.terminal || pending != null) {
      throw StateError('Resolve pending submissions before ending the session');
    }
    return _status(LearningSessionStatus.abandoned);
  }

  LearningSessionLifecycle _status(LearningSessionStatus status) =>
      LearningSessionLifecycle._(
          session: session.advance(status: status),
          commits: commits,
          promptId: promptId,
          item: item,
          support: support,
          pending: pending,
          completion: completion);

  LearningSessionLifecycle finish(
      {required String completionId, required DateTime completedAt}) {
    final previous = completion;
    if (previous != null) {
      if (previous.id == completionId &&
          previous.completedAt ==
              DateTime.fromMillisecondsSinceEpoch(
                  completedAt.millisecondsSinceEpoch,
                  isUtc: true) &&
          completedAt.isUtc) {
        return this;
      }
      throw EvidenceConflict('Completion was replayed with different data');
    }
    _active();
    if (pending != null ||
        commits.completedPromptIds.length != session.plannedItemCount) {
      throw StateError('Completion requires all planned items to be committed');
    }
    final attempts = commits.attempts;
    final summary = SessionCompletion(
      id: completionId,
      sessionId: session.id,
      learnerId: session.learnerId,
      completedAt: completedAt,
      plannedItemCount: session.plannedItemCount,
      completedItemCount: commits.completedPromptIds.length,
      attemptCount: attempts.length,
      incorrectCount: attempts.where((entry) => !entry.result.correct).length,
      independentCorrectCount:
          attempts.where((entry) => entry.result.independentlyCorrect).length,
      assistedCorrectCount: attempts
          .where((entry) =>
              entry.result.correct && !entry.result.independentlyCorrect)
          .length,
    );
    return LearningSessionLifecycle._(
        session: session.advance(status: LearningSessionStatus.completed),
        commits: commits,
        promptId: promptId,
        item: item,
        support: support,
        completion: summary);
  }
}
