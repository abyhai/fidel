import 'dart:math';
import '../curriculum/fidel_catalog.dart';

class MatchingQuestion {
  MatchingQuestion(this.target, List<String> choices)
      : choices = List.unmodifiable(choices);
  final String target;
  final List<String> choices;

  factory MatchingQuestion.generate(Random random, {int choiceCount = 3}) {
    if (choiceCount < 2 || choiceCount > 4) {
      throw ArgumentError.value(choiceCount);
    }
    final family = FidelCatalog.families[random.nextInt(FidelCatalog.families.length)];
    final target = family.orders[random.nextInt(7)];
    final distractors = family.orders.where((glyph) => glyph != target).toList()
      ..shuffle(random);
    final choices = [target, ...distractors.take(choiceCount - 1)]..shuffle(random);
    return MatchingQuestion(target, choices);
  }
}

class MatchingSession {
  MatchingSession({required this.random, this.length = 5, this.choiceCount = 3}) {
    if (length < 1) throw ArgumentError.value(length);
    question = MatchingQuestion.generate(random, choiceCount: choiceCount);
  }
  final Random random;
  final int length;
  final int choiceCount;
  late MatchingQuestion question;
  int completed = 0;
  int independentCorrect = 0;
  bool assisted = false;
  bool answered = false;
  bool get finished => completed == length;

  void hint() {
    if (!answered && !finished) assisted = true;
  }

  bool answer(String glyph) {
    if (answered || finished || !question.choices.contains(glyph)) return false;
    if (glyph != question.target) {
      assisted = true;
      return false;
    }
    if (!assisted) independentCorrect++;
    completed++;
    answered = true;
    return true;
  }

  void next() {
    if (!answered || finished) return;
    question = MatchingQuestion.generate(random, choiceCount: choiceCount);
    assisted = false;
    answered = false;
  }
}
