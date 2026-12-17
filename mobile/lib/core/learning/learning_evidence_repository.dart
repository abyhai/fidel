import 'durable_evidence.dart';

/// Local durable assessed outcomes, separately from legacy matching aggregates.
///
/// Details expire ninety days after issue. Every operation first reapplies
/// expiry, including after a device-backup restore. A missing/expired session
/// cannot be recreated by a submission. There is no network service here.
abstract interface class LearningEvidenceRepository {
  Future<SessionIssueTicket> prepareEvidenceSession(String learnerId);
  Future<DurableEvidenceSession> issueEvidenceSession(
      SessionIssueCommand command);
  Future<DurableEvidenceSession> loadEvidenceSession(String sessionId);
  Future<EvidenceReduction> applyEvidenceCommand(
      DurableEvidenceCommand command);
  Future<LearnerEvidenceSummary> evidenceSummary(String learnerId);

  /// Removes expired detail envelopes; cumulative summaries remain per learner.
  Future<int> pruneEvidence();
}
