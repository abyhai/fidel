import 'dart:math';
import 'package:fidel_kids/core/games/family_train.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('train accepts only the next order and prevents duplicates', () {
    final game = FamilyTrain(Random(42));
    expect(game.choices.toSet(), game.orders.toSet());
    expect(game.answer(game.orders[1]), isFalse);
    expect(game.position, 0);
    expect(game.mistakes, 1);
    game.hint();
    expect(game.assisted, isTrue);
    for (final glyph in game.orders) {
      expect(game.answer(glyph), isTrue);
      expect(game.answer(glyph), isFalse);
    }
    expect(game.finished, isTrue);
    expect(game.target, isNull);
    expect(game.mistakes, 1);
  });
}
