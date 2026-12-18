import 'dart:math';
import '../curriculum/fidel_catalog.dart';

class MatchingQuestion {
  MatchingQuestion(this.target, List<String> choices)
      : choices = List.unmodifiable(choices);
  final String target;
  final List<String> choices;

  factory MatchingQuestion.generate(Random random,
      {int choiceCount = 3,
      String? reviewTarget,
      Map<String, List<String>> confusionChoices = const {}}) {
    if (choiceCount < 2 || choiceCount > 4) {
      throw ArgumentError.value(choiceCount);
    }
    final family = reviewTarget == null
        ? FidelCatalog.families[random.nextInt(FidelCatalog.families.length)]
        : FidelCatalog.families
            .firstWhere((f) => f.orders.contains(reviewTarget));
    final target = reviewTarget ?? family.orders[random.nextInt(7)];
    final distractors = family.orders.where((glyph) => glyph != target).toList()
      ..shuffle(random);
    final comparisons = {...?confusionChoices[target], ...distractors}
        .where((g) => g != target);
    final choices = [target, ...comparisons.take(choiceCount - 1)]
      ..shuffle(random);
    return MatchingQuestion(target, choices);
  }
}

class MatchingSession {
  MatchingSession(
      {required this.random,
      this.length = 5,
      this.choiceCount = 3,
      Iterable<String> reviewTargets = const [],
      this.confusionChoices = const {}})
      : _review = reviewTargets.toSet().toList() {
    if (length < 1) throw ArgumentError.value(length);
    question = _generate();
  }
  final List<String> _review;
  MatchingQuestion _generate() => MatchingQuestion.generate(random,
      choiceCount: choiceCount,
      confusionChoices: confusionChoices,
      reviewTarget: _review.isEmpty ? null : _review.removeAt(0));
  final Random random;
  final int length;
  final int choiceCount;
  final Map<String, List<String>> confusionChoices;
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
    question = _generate();
    assisted = false;
    answered = false;
  }
}
