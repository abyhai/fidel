/// Provisional mastery rule: three consecutive independent correct attempts.
/// Assisted answers do not qualify. Scheduling uses explicit UTC timestamps.
final class Mastery {
  const Mastery(
      {this.attempts = 0, this.correct = 0, this.streak = 0, this.dueAt});

  final int attempts;
  final int correct;
  final int streak;
  final DateTime? dueAt;
  bool get mastered => streak >= 3;

  Mastery record(
      {required bool correctAnswer,
      required bool assisted,
      required DateTime now}) {
    final independent = correctAnswer && !assisted;
    final nextStreak = independent ? streak + 1 : 0;
    final interval = !independent
        ? const Duration(minutes: 10)
        : Duration(
            days: switch (nextStreak) {
            1 => 1,
            2 => 3,
            3 => 7,
            4 => 14,
            _ => 30,
          });
    return Mastery(
      attempts: attempts + 1,
      correct: correct + (correctAnswer ? 1 : 0),
      streak: nextStreak,
      dueAt: now.toUtc().add(interval),
    );
  }
}
