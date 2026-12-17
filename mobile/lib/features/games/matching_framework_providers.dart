import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/games/framework/game_configuration.dart';
import '../../core/games/framework/game_registry.dart';
import '../../core/games/framework/game_round.dart';
import '../../core/journey/journey_controller.dart';

final gameRegistryProvider =
    Provider<GameRegistry>((ref) => GameRegistry.current);

/// Each explicit launch gets a fresh source. Tests inject SeededGameRandom;
/// seeds and randomized plans are never added to persistent learner data.
final matchingRandomFactoryProvider =
    Provider<Random Function()>((ref) => Random.new);

typedef MatchingRoundFactory = GameRound Function(
    String definitionId, MatchingConfiguration configuration);

typedef RegisteredGameRoundFactory = GameRound Function(
    String definitionId, GameConfiguration configuration);

/// General launch seam; the existing matching provider and random override API
/// remain available. All factories use the same registry and injected UTC clock.
final gameRoundFactoryProvider = Provider<RegisteredGameRoundFactory>((ref) =>
    (definitionId, configuration) => ref
        .read(gameRegistryProvider)
        .require(definitionId)
        .createRound(configuration,
            random: ref.read(matchingRandomFactoryProvider)(),
            clock: () => ref.read(journeyClockProvider)().toUtc()));

final matchingRoundFactoryProvider = Provider<MatchingRoundFactory>((ref) =>
    (definitionId, configuration) =>
        ref.read(gameRoundFactoryProvider)(definitionId, configuration));
