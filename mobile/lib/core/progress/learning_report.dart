import 'mastery.dart';

class LearningReport {
  LearningReport(Map<String, Mastery> records, DateTime now)
      : practiced = records.values.where((m) => m.attempts > 0).length,
        mastered = records.values.where((m) => m.mastered).length,
        attempts = records.values.fold(0, (sum, m) => sum + m.attempts),
        correct = records.values.fold(0, (sum, m) => sum + m.correct),
        due = List.unmodifiable(records.entries
            .where((e) => e.value.dueAt != null && !e.value.dueAt!.isAfter(now))
            .map((e) => e.key));
  final int practiced, mastered, attempts, correct;
  final List<String> due;
  double? get accuracy => attempts == 0 ? null : correct / attempts;
}
