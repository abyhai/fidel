import 'learning_evidence.dart';

final class EvidenceConflict extends StateError {
  EvidenceConflict(super.message);
}

final class AttemptCommitReceipt {
  const AttemptCommitReceipt(this.attempt);
  final LearningAttempt attempt;
}

final class AttemptCommitDecision {
  const AttemptCommitDecision(
      {required this.next, required this.receipt, required this.replayed});
  final EvidenceCommitContract next;
  final AttemptCommitReceipt receipt;
  final bool replayed;
}

/// An immutable, in-memory conformance value for future transaction adapters.
/// This is not a repository, a durable receipt store, or runtime collection.
/// Retention and the durable replay horizon are intentionally unspecified.
final class EvidenceCommitContract {
  EvidenceCommitContract(LearningSession binding) : this._(binding, const []);
  EvidenceCommitContract._(this.binding, List<LearningAttempt> attempts)
      : attempts = List.unmodifiable(attempts);

  final LearningSession binding;
  final List<LearningAttempt> attempts;
  int get nextSequence => attempts.length + 1;
  Set<String> get completedPromptIds => Set.unmodifiable(attempts
      .where((attempt) => attempt.result.correct)
      .map((attempt) => attempt.promptId));

  AttemptCommitDecision accept(LearningAttempt attempt) {
    final previous =
        attempts.where((entry) => entry.id == attempt.id).firstOrNull;
    if (previous != null) {
      if (!previous.sameEvidence(attempt)) {
        throw EvidenceConflict('Attempt ID was reused with different evidence');
      }
      return AttemptCommitDecision(
          next: this, receipt: AttemptCommitReceipt(previous), replayed: true);
    }
    if (attempt.sessionId != binding.id ||
        attempt.learnerId != binding.learnerId ||
        attempt.activity != binding.activity ||
        attempt.item.curriculumVersion != binding.curriculumVersion) {
      throw EvidenceConflict('Attempt does not belong to the bound session');
    }
    if (attempt.sequence != nextSequence) {
      throw EvidenceConflict('Attempt sequence is stale or has a gap');
    }
    final promptAttempts =
        attempts.where((entry) => entry.promptId == attempt.promptId).toList();
    if (attempts.isNotEmpty &&
        !attempts.last.result.correct &&
        attempts.last.promptId != attempt.promptId) {
      throw EvidenceConflict('The current prompt has not been resolved');
    }
    if (promptAttempts.any((entry) => entry.result.correct) ||
        attempt.attemptNumber != promptAttempts.length + 1 ||
        promptAttempts.any((entry) => entry.item != attempt.item)) {
      throw EvidenceConflict(
          'Prompt was resolved, changed, or has a stale ordinal');
    }
    if (promptAttempts.isNotEmpty &&
        attempt.result.assistance != AssistanceLevel.retry &&
        attempt.result.assistance != AssistanceLevel.hintAndRetry) {
      throw EvidenceConflict(
          'A retry cannot discard its earlier incorrect choice');
    }
    if (promptAttempts.any((entry) =>
            entry.result.assistance == AssistanceLevel.hint ||
            entry.result.assistance == AssistanceLevel.hintAndRetry) &&
        attempt.result.assistance != AssistanceLevel.hintAndRetry) {
      throw EvidenceConflict('A retry cannot discard its earlier hint');
    }
    if (completedPromptIds.length >= binding.plannedItemCount) {
      throw EvidenceConflict('The planned items have already been resolved');
    }
    final next = EvidenceCommitContract._(binding, [...attempts, attempt]);
    return AttemptCommitDecision(
        next: next, receipt: AttemptCommitReceipt(attempt), replayed: false);
  }
}
