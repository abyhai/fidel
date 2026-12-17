import 'dart:math';
import 'package:fidel_kids/core/games/matching_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('generated choices are unique and include target', () {
    final random = Random(42);
    for (final count in [2, 3, 4]) {
      for (var i = 0; i < 100; i++) {
        final q = MatchingQuestion.generate(random, choiceCount: count);
        expect(q.choices.toSet().length, count);
        expect(q.choices, contains(q.target));
      }
    }
  });
  test('assistance and retries do not inflate independent score', () {
    final game = MatchingSession(random: Random(1), length: 2);
    expect(
        game.answer(
            game.question.choices.firstWhere((g) => g != game.question.target)),
        isFalse);
    expect(game.answer(game.question.target), isTrue);
    expect(game.independentCorrect, 0);
    expect(game.answer(game.question.target), isFalse);
    game.next();
    expect(game.answer(game.question.target), isTrue);
    expect(game.finished, isTrue);
    expect(game.independentCorrect, 1);
  });
}
