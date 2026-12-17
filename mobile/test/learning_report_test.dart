import 'package:fidel_kids/core/progress/learning_report.dart';
import 'package:fidel_kids/core/progress/mastery.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('empty report has no misleading accuracy', () {
    final report = LearningReport({}, DateTime.utc(2026));
    expect(report.accuracy, isNull);
    expect(report.practiced, 0);
  });
  test('report counts attempts and due glyphs', () {
    final now = DateTime.utc(2026);
    final report = LearningReport({
      'ሀ': Mastery(attempts: 4, correct: 3, streak: 3, dueAt: now),
      'ሁ': Mastery(
          attempts: 2,
          correct: 1,
          streak: 0,
          dueAt: now.add(const Duration(days: 1))),
    }, now);
    expect(report.practiced, 2);
    expect(report.mastered, 1);
    expect(report.attempts, 6);
    expect(report.accuracy, closeTo(4 / 6, 0.001));
    expect(report.due, ['ሀ']);
  });
}
