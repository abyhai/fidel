import 'package:fidel_kids/core/games/balloon_visual_plan.dart';
import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/games/matching_game.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all age defaults produce immutable valid visual balloon choices', () {
    for (final age in AgeBand.values) {
      final config = MatchingConfiguration(ageBand: age);
      final session = MatchingSession(
          random: SeededGameRandom(42),
          length: config.length,
          choiceCount: config.choices);
      for (var index = 0; index < config.length; index++) {
        final plan = BalloonVisualPlan(session.question);
        expect(plan.balloons.length, config.choices);
        expect(plan.balloons.map((b) => b.id).toSet().length, config.choices);
        expect(plan.balloons.map((b) => b.glyph), contains(plan.target));
        expect(() => plan.balloons.clear(), throwsUnsupportedError);
        session.answer(plan.target);
        session.next();
      }
      expect(session.finished, isTrue);
      expect(session.independentCorrect, config.length);
    }
  });

  test('seeded questions and stable choice identities are reproducible', () {
    List<String> sequence() {
      final random = SeededGameRandom(123);
      return [
        for (var i = 0; i < 10; i++)
          BalloonVisualPlan(MatchingQuestion.generate(random, choiceCount: 4))
      ]
          .map((p) =>
              '${p.target}:${p.balloons.map((b) => "${b.id}=${b.glyph}").join(",")}')
          .toList();
    }

    expect(sequence(), sequence());
  });

  test('presentation preserves explicit choice order and does not score', () {
    final session = MatchingSession(random: SeededGameRandom(1), length: 1);
    final question = session.question;
    final plan = BalloonVisualPlan(question);
    expect(plan.balloons.map((b) => b.glyph), question.choices);
    expect(session.completed, 0);
    expect(session.assisted, isFalse);
    session.hint();
    session.answer(plan.target);
    expect(session.independentCorrect, 0);
  });

  test('invalid targets, duplicate choices and unknown glyphs fail closed', () {
    for (final question in [
      MatchingQuestion('A', ['A', 'ሀ']),
      MatchingQuestion('ሀ', ['ሀ', 'ሀ']),
      MatchingQuestion('ሀ', ['ሁ', 'ሂ']),
      MatchingQuestion('ሀ', ['ሀ']),
      MatchingQuestion('ሀ', ['ሀ', 'A']),
      MatchingQuestion('ሀ', ['ሀ', 'ሁ', 'ሂ', 'ሃ', 'ሄ']),
    ]) {
      expect(() => BalloonVisualPlan(question), throwsFormatException);
    }
  });
}
