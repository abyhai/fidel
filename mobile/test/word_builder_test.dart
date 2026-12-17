import 'dart:math';
import 'package:fidel_kids/core/reading/vocabulary.dart';
import 'package:fidel_kids/core/reading/word_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all vocabulary words can be built including repeated letters', () {
    for (final word in vocabulary) {
      final game = WordBuilder(word, Random(42));
      expect(game.select(-1), isFalse);
      for (final glyph in word.letters) {
        final index = List.generate(game.tiles.length, (i) => i)
            .firstWhere((i) => !game.used(i) && game.tiles[i] == glyph);
        expect(game.select(index), isTrue);
        expect(game.select(index), isFalse);
      }
      expect(game.finished, isTrue);
      expect(game.built, word.word);
    }
  });
}
