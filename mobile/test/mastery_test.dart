import 'package:fidel_kids/core/progress/mastery.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 1, 1);
  test('three independent successes establish mastery', () {
    var state = const Mastery();
    for (var i = 0; i < 3; i++) {
      state = state.record(correctAnswer: true, assisted: false, now: now);
    }
    expect(state.mastered, isTrue);
    expect(state.attempts, 3);
    expect(state.dueAt, now.add(const Duration(days: 7)));
    state = state.record(correctAnswer: false, assisted: false, now: now);
    expect(state.mastered, isFalse);
    expect(state.dueAt, now.add(const Duration(minutes: 10)));
  });

  test('assisted success does not establish mastery', () {
    final state = const Mastery(streak: 2)
        .record(correctAnswer: true, assisted: true, now: now);
    expect(state.streak, 0);
    expect(state.correct, 1);
    expect(state.mastered, isFalse);
  });
}
