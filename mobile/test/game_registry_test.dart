import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/games/framework/game_registry.dart';
import 'package:fidel_kids/core/games/framework/game_round.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/reading/vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('built-in registry maps exactly the four existing assessed activities',
      () {
    final definitions = GameRegistry.current.definitions;
    expect(definitions.keys,
        ['detective', 'personalized-practice', 'family-train', 'word-builder']);
    expect(definitions.values.map((definition) => definition.activity.kind), [
      LearningActivityKind.detective,
      LearningActivityKind.personalizedPractice,
      LearningActivityKind.familyTrain,
      LearningActivityKind.wordBuilder,
    ]);
    expect(() => definitions.clear(), throwsUnsupportedError);
    expect(() => GameRegistry.current.require('unknown'), throwsArgumentError);
  });

  test(
      'a new presentation definition registers through the composition list only',
      () {
    final variant = GameDefinition(
      id: 'test-visual-variant',
      activity: const LearningActivity(LearningActivityKind.detective),
      createRound: (configuration, random, clock) => MatchingGameRound(
          activity: const LearningActivity(LearningActivityKind.detective),
          configuration: configuration as MatchingConfiguration,
          random: random,
          clock: clock),
    );
    final supplied = [...GameRegistry.current.definitions.values, variant];
    final registry = GameRegistry(supplied);
    supplied.clear();
    expect(registry.require('test-visual-variant'), same(variant));
    final round = variant.createRound(
        MatchingConfiguration(ageBand: AgeBand.toddler),
        random: SeededGameRandom(0));
    expect(round.plannedItemCount, 3);
    expect(round.currentPrompt!.choices, hasLength(2));
    expect(round.activity.id, 'fidel.detective');
    expect(GameRegistry.current.definitions, hasLength(4));
    // Definition IDs are not silently persisted as new assessed task kinds.
  });

  test('duplicate, malformed and exploration registrations reject', () {
    final definition = GameRegistry.current.require('detective');
    expect(() => GameRegistry([definition, definition]), throwsArgumentError);
    for (final id in ['', 'Has Spaces', 'test/remote', ' test', 'game.']) {
      expect(
          () => GameDefinition(
              id: id,
              activity: definition.activity,
              createRound: (_, random, clock) =>
                  FamilyTrainGameRound(random: random, clock: clock)),
          throwsFormatException);
    }
    expect(
        () => GameDefinition(
            id: 'browse',
            activity: const LearningActivity(LearningActivityKind.exploration),
            createRound: (_, random, clock) =>
                FamilyTrainGameRound(random: random, clock: clock)),
        throwsFormatException);
  });

  test('factory activity and configuration mismatches fail visibly', () {
    final invalid = GameDefinition(
        id: 'test-mismatch',
        activity: const LearningActivity(LearningActivityKind.detective),
        createRound: (_, random, clock) =>
            FamilyTrainGameRound(random: random, clock: clock));
    expect(
        () => invalid.createRound(const FamilyTrainConfiguration(),
            random: SeededGameRandom(0)),
        throwsStateError);
    for (final id in ['detective', 'personalized-practice']) {
      expect(
          () => GameRegistry.current.require(id).createRound(
              const FamilyTrainConfiguration(),
              random: SeededGameRandom(0)),
          throwsArgumentError);
    }
    for (final id in ['family-train', 'word-builder']) {
      expect(
          () => GameRegistry.current.require(id).createRound(
              MatchingConfiguration(ageBand: AgeBand.preschool),
              random: SeededGameRandom(0)),
          throwsArgumentError);
    }
  });

  test('fixed seeded engine traces match on native and actual browsers', () {
    final configuration = MatchingConfiguration(ageBand: AgeBand.preschool);
    final matching = GameRegistry.current.require('detective');
    for (final (seed, target, choices) in [
      (0, 'ቆ', ['ቅ', 'ቆ', 'ቀ']),
      (42, 'ሁ', ['ሁ', 'ህ', 'ሆ']),
    ]) {
      final round =
          matching.createRound(configuration, random: SeededGameRandom(seed));
      expect(round.currentPrompt!.targetGlyph, target);
      expect(
          round.currentPrompt!.choices.map((choice) => choice.glyph), choices);
    }
    final train = GameRegistry.current.require('family-train').createRound(
        const FamilyTrainConfiguration(),
        random: SeededGameRandom(42));
    expect(train.currentPrompt!.targetGlyph, 'ሀ');
    expect(train.currentPrompt!.choices.map((choice) => choice.glyph),
        ['ሄ', 'ህ', 'ሆ', 'ሃ', 'ሀ', 'ሂ', 'ሁ']);
    final word = GameRegistry.current.require('word-builder').createRound(
        WordBuilderConfiguration(vocabulary.first),
        random: SeededGameRandom(42));
    expect(word.plannedItemCount, vocabulary.first.letters.length);
    expect(word.currentPrompt!.targetGlyph, 'ማ');
    expect(word.currentPrompt!.choices.map((choice) => choice.id),
        ['tile.0', 'tile.1']);
    expect(word.supportsHint, isFalse);
  });
}
