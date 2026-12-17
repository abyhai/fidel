import 'dart:math';

import '../../learning/learning_evidence.dart';
import 'game_configuration.dart';
import 'game_round.dart';

typedef GameRoundFactory = GameRound Function(
    GameConfiguration configuration, Random random, DateTime Function() clock);

/// A presentation/engine registration maps explicitly to an existing evidence
/// activity. Its definition ID is not another persisted activity or skill ID.
final class GameDefinition {
  GameDefinition({
    required this.id,
    required this.activity,
    required GameRoundFactory createRound,
  }) : _createRound = createRound {
    if (!RegExp(r'^[a-z][a-z0-9]*(?:[._-][a-z0-9]+)*$').hasMatch(id) ||
        id.length > 128 ||
        activity.skill == null) {
      throw const FormatException('Invalid assessed game registration');
    }
  }
  final String id;
  final LearningActivity activity;
  final GameRoundFactory _createRound;

  GameRound createRound(GameConfiguration configuration,
      {required Random random, DateTime Function()? clock}) {
    final round = _createRound(
        configuration, random, clock ?? (() => DateTime.now().toUtc()));
    if (round.activity != activity) {
      round.invalidate();
      throw StateError('Factory returned a different evidence activity');
    }
    return round;
  }
}

final class GameRegistry {
  GameRegistry(Iterable<GameDefinition> definitions)
      : definitions = _definitions(definitions);
  final Map<String, GameDefinition> definitions;

  GameDefinition require(String id) =>
      definitions[id] ?? (throw ArgumentError.value(id, 'id', 'Unknown game'));

  /// Existing tasks only. This list does not register approved lessons, audio
  /// games, linguistic rules or new educational content.
  static final current = GameRegistry([
    GameDefinition(
      id: 'detective',
      activity: const LearningActivity(LearningActivityKind.detective),
      createRound: (configuration, random, clock) => MatchingGameRound(
        activity: const LearningActivity(LearningActivityKind.detective),
        configuration: _matching(configuration),
        random: random,
        clock: clock,
      ),
    ),
    GameDefinition(
      id: 'personalized-practice',
      activity:
          const LearningActivity(LearningActivityKind.personalizedPractice),
      createRound: (configuration, random, clock) => MatchingGameRound(
        activity:
            const LearningActivity(LearningActivityKind.personalizedPractice),
        configuration: _matching(configuration),
        random: random,
        clock: clock,
      ),
    ),
    GameDefinition(
      id: 'family-train',
      activity: const LearningActivity(LearningActivityKind.familyTrain),
      createRound: (configuration, random, clock) {
        if (configuration is! FamilyTrainConfiguration) {
          throw ArgumentError('Expected FamilyTrainConfiguration');
        }
        return FamilyTrainGameRound(random: random, clock: clock);
      },
    ),
    GameDefinition(
      id: 'word-builder',
      activity: const LearningActivity(LearningActivityKind.wordBuilder),
      createRound: (configuration, random, clock) {
        if (configuration is! WordBuilderConfiguration) {
          throw ArgumentError('Expected WordBuilderConfiguration');
        }
        return WordBuilderGameRound(
            configuration: configuration, random: random, clock: clock);
      },
    ),
  ]);
}

MatchingConfiguration _matching(GameConfiguration configuration) =>
    configuration is MatchingConfiguration
        ? configuration
        : (throw ArgumentError('Expected MatchingConfiguration'));

Map<String, GameDefinition> _definitions(Iterable<GameDefinition> definitions) {
  final result = <String, GameDefinition>{};
  for (final definition in definitions) {
    if (result.containsKey(definition.id)) {
      throw ArgumentError.value(definition.id, 'id', 'Duplicate game');
    }
    result[definition.id] = definition;
  }
  return Map.unmodifiable(result);
}
