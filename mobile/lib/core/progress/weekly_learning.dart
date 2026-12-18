import '../learning/durable_evidence.dart';

/// A trailing seven-day view of retained detail, never inferred from lifetime
/// totals. Restored summary-only backups correctly have no dated observations.
final class WeeklyLearning {
  WeeklyLearning(Iterable<DurableEvidenceSession> sessions, String learnerId,
      DateTime now) {
    final end = now.toUtc();
    final start = end.subtract(const Duration(days: 7));
    bool inWindow(DateTime time) => !time.isBefore(start) && !time.isAfter(end);
    for (final session in sessions) {
      if (session.session.learnerId != learnerId) {
        throw ArgumentError('Mixed learners');
      }
      for (final attempt in session.attempts) {
        if (!inWindow(attempt.occurredAt)) continue;
        attempts++;
        if (attempt.result.independentlyCorrect && attempt.attemptNumber == 1) {
          independentCorrect++;
        } else if (attempt.result.correct) {
          assistedCorrect++;
        } else {
          incorrect++;
        }
      }
      if (session.completion != null &&
          inWindow(session.completion!.completedAt)) {
        completed++;
      }
    }
  }
  int attempts = 0,
      independentCorrect = 0,
      assistedCorrect = 0,
      incorrect = 0,
      completed = 0;
}
