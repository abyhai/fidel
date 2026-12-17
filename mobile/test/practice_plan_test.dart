import 'dart:math';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/progress/practice_plan.dart';
import 'package:fidel_kids/core/games/matching_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('age bands set practice length and difficulty', () {
    expect(PracticePlan(AgeBand.toddler, []).choices, 2);
    expect(PracticePlan(AgeBand.preschool, []).length, 5);
    expect(PracticePlan(AgeBand.earlyReader, []).choices, 4);
  });
  test('due letters are prioritized without duplicate targets', () {
    final plan = PracticePlan(AgeBand.toddler, ['ሙ', 'ሙ', 'ቤ']);
    final game = MatchingSession(random: Random(1), reviewTargets: plan.due);
    expect(game.question.target, 'ሙ');
    game.answer('ሙ');
    game.next();
    expect(game.question.target, 'ቤ');
  });
}
