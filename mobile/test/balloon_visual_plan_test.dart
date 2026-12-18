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
    expect(sequence().take(3), [
      'ዌ:balloon-0=ወ,balloon-1=ዌ,balloon-2=ዊ,balloon-3=ዋ',
      'ሱ:balloon-0=ሱ,balloon-1=ሰ,balloon-2=ሴ,balloon-3=ሳ',
      'ፒ:balloon-0=ፐ,balloon-1=ፖ,balloon-2=ፑ,balloon-3=ፒ',
    ]);
  });

  test('every age permits explicit choice and session length overrides', () {
    for (final age in AgeBand.values) {
      for (final choices in [2, 3, 4]) {
        final config =
            MatchingConfiguration(ageBand: age, choices: choices, length: 2);
        final session = MatchingSession(
            random: SeededGameRandom(42),
            length: config.length,
            choiceCount: config.choices);
        for (var index = 0; index < config.length; index++) {
          final plan = BalloonVisualPlan(session.question);
          expect(plan.balloons.length, choices);
          expect(plan.balloons.map((b) => b.id),
              List.generate(choices, (i) => 'balloon-$i'));
          session.answer(plan.target);
          session.next();
        }
        expect(session.finished, isTrue);
        expect(session.independentCorrect, 2);
      }
    }
  });

  test('wrong answers and rebuilding preserve choice identities and assistance',
      () {
    final session = MatchingSession(random: SeededGameRandom(1), length: 2);
    final original = BalloonVisualPlan(session.question);
    final wrong =
        original.balloons.firstWhere((b) => b.glyph != original.target);
    expect(session.answer(wrong.glyph), isFalse);
    final retry = BalloonVisualPlan(session.question);
    expect(retry.target, original.target);
    expect(retry.balloons.map((b) => '${b.id}=${b.glyph}'),
        original.balloons.map((b) => '${b.id}=${b.glyph}'));
    expect(session.assisted, isTrue);
    expect(session.answer(retry.target), isTrue);
    expect(session.independentCorrect, 0);
    session.next();
    expect(session.assisted, isFalse);
    expect(original.balloons.map((b) => b.glyph), isNotEmpty);
    expect(original.target, retry.target);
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
