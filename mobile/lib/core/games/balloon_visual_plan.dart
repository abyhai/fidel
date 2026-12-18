import 'framework/game_configuration.dart';
import 'matching_game.dart';

/// An ephemeral presentation of the existing visual-matching question.
/// No timer, pronunciation, curriculum approval or independent scoring.
final class BalloonVisualPlan {
  BalloonVisualPlan(MatchingQuestion question) : target = question.target {
    gameGlyphReference(target);
    if (question.choices.length < 2 ||
        question.choices.length > 4 ||
        question.choices.toSet().length != question.choices.length ||
        !question.choices.contains(target)) {
      throw const FormatException('Expected unique choices containing target');
    }
    for (final glyph in question.choices) {
      gameGlyphReference(glyph);
    }
    balloons = List.unmodifiable([
      for (var index = 0; index < question.choices.length; index++)
        BalloonVisualChoice('balloon-$index', question.choices[index]),
    ]);
  }

  final String target;
  late final List<BalloonVisualChoice> balloons;
}

final class BalloonVisualChoice {
  const BalloonVisualChoice(this.id, this.glyph);
  final String id;
  final String glyph;
}
