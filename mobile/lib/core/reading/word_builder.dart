import 'dart:math';
import 'vocabulary.dart';

class WordBuilder {
  WordBuilder(this.word, Random random)
      : tiles = List.unmodifiable(word.letters.toList()..shuffle(random));
  final VocabularyWord word;
  final List<String> tiles;
  final Set<int> _used = {};
  int get position => _used.length;
  bool get finished => position == tiles.length;
  bool used(int index) => _used.contains(index);
  String get built => word.letters.take(position).join();
  bool select(int index) {
    if (finished || index < 0 || index >= tiles.length || used(index)) {
      return false;
    }
    if (tiles[index] != word.letters[position]) return false;
    _used.add(index);
    return true;
  }
}
