import 'package:fidel_kids/core/design/fidel_icon.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/framework/game_registry.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'package:fidel_kids/features/games/matching_framework_providers.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:fidel_kids/features/games/presentation/game_presentation_catalog.dart';
import 'package:fidel_kids/features/games/presentation/game_presentation_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

GamePresentation _copy(GamePresentation entry,
        {String? id,
        GamePlacement? placement,
        GamePresentationDestination? destination}) =>
    GamePresentation(
      definitionId: id ?? entry.definitionId,
      title: entry.title,
      subtitle: entry.subtitle,
      icon: entry.icon,
      color: entry.color,
      placement: placement ?? entry.placement,
      destination: destination ?? entry.destination,
    );

GameDefinition _variant() {
  final original = GameRegistry.current.require('detective');
  return GameDefinition(
      id: 'test-visual-variant',
      activity: original.activity,
      createRound: (configuration, random, clock) =>
          original.createRound(configuration, random: random, clock: clock));
}

void main() {
  test('current mappings retain exact IDs, order and surface placement', () {
    final catalog = currentGamePresentationCatalog(GameRegistry.current);
    expect(catalog.entries.map((entry) => entry.definitionId),
        ['detective', 'family-train', 'personalized-practice', 'word-builder']);
    expect(catalog.featured, same(catalog.require('detective')));
    expect(catalog.featured.destination, isA<FeaturedGameDestination>());
    expect(catalog.adventures.map((entry) => entry.definitionId),
        ['family-train', 'personalized-practice']);
    expect(catalog.embeddedRead.single.definitionId, 'word-builder');
    expect(catalog.embeddedRead.single.destination,
        isA<EmbeddedReadGameDestination>());
    expect(catalog.byId.keys.toSet(),
        GameRegistry.current.definitions.keys.toSet());
    expect(() => catalog.require('missing'), throwsArgumentError);
  });

  test('existing bilingual copy, original icons and palette stay intact', () {
    final catalog = currentGamePresentationCatalog(GameRegistry.current);
    expect(catalog.entries.map((entry) => entry.title.english),
        ['Fidel Detective', 'Family Train', 'My practice', 'Reading Academy']);
    expect(catalog.entries.map((entry) => entry.title.amharic),
        ['ፊደል ፈልግ', 'የፊደል ባቡር', 'የእኔ ልምምድ', 'የንባብ ትምህርት']);
    expect(catalog.entries.map((entry) => entry.subtitle.english), [
      'Can you find the same letter?',
      'Put the seven letters in order.',
      'A little review, just for you.',
      'Pick a picture. Build its word!',
    ]);
    expect(catalog.entries.map((entry) => entry.subtitle.amharic), [
      'ተመሳሳይ ፊደል ፈልግ።',
      'ፊደሎቹን በቅደም ተከተል ምረጥ።',
      'የፊደል ልምምድ።',
      'ፊደሎቹን በቅደም ተከተል ምረጥ',
    ]);
    expect(catalog.entries.map((entry) => entry.icon), [
      FidelIconType.search,
      FidelIconType.train,
      FidelIconType.leaf,
      FidelIconType.read,
    ]);
    expect(catalog.entries.map((entry) => entry.color), [
      FidelColors.sky,
      FidelColors.peach,
      FidelColors.mint,
      FidelColors.sky,
    ]);
    for (final entry in catalog.entries) {
      expect(entry.title.resolve(amharic: false), entry.title.english);
      expect(entry.title.resolve(amharic: true), entry.title.amharic);
    }
  });

  test('catalog copies its input and every exposed collection is immutable',
      () {
    final supplied =
        currentGamePresentationCatalog(GameRegistry.current).entries.toList();
    final catalog = GamePresentationCatalog(
        registry: GameRegistry.current, entries: supplied);
    supplied.clear();
    expect(catalog.entries, hasLength(4));
    expect(() => catalog.entries.clear(), throwsUnsupportedError);
    expect(() => catalog.byId.clear(), throwsUnsupportedError);
    expect(() => catalog.adventures.clear(), throwsUnsupportedError);
    expect(() => catalog.embeddedRead.clear(), throwsUnsupportedError);
  });

  test('duplicate, unknown and missing registry mappings reject', () {
    final entries =
        currentGamePresentationCatalog(GameRegistry.current).entries;
    for (final invalid in [
      [...entries, entries.first],
      [...entries, _copy(entries[1], id: 'not-registered')],
      entries.where((entry) => entry.definitionId != 'word-builder').toList(),
    ]) {
      expect(
          () => GamePresentationCatalog(
              registry: GameRegistry.current, entries: invalid),
          throwsArgumentError);
    }
  });

  test('every placement rejects a mismatched destination', () {
    final entries =
        currentGamePresentationCatalog(GameRegistry.current).entries;
    for (final (id, destination) in <(String, GamePresentationDestination)>[
      ('detective', const EmbeddedReadGameDestination()),
      ('family-train', const FeaturedGameDestination()),
      (
        'word-builder',
        AdventureGameDestination(
            createWidget: ({required amharic}) => const SizedBox())
      ),
    ]) {
      expect(
          () =>
              GamePresentationCatalog(registry: GameRegistry.current, entries: [
                for (final entry in entries)
                  entry.definitionId == id
                      ? _copy(entry, destination: destination)
                      : entry,
              ]),
          throwsArgumentError);
    }
  });

  test(
      'zero or multiple featured slots reject without inventing another surface',
      () {
    final entries =
        currentGamePresentationCatalog(GameRegistry.current).entries;
    expect(
        () => GamePresentationCatalog(registry: GameRegistry.current, entries: [
              _copy(entries.first,
                  placement: GamePlacement.playAdventure,
                  destination: AdventureGameDestination(
                      createWidget: ({required amharic}) => const SizedBox())),
              ...entries.skip(1),
            ]),
        throwsArgumentError);
    final registry =
        GameRegistry([...GameRegistry.current.definitions.values, _variant()]);
    expect(
        () => GamePresentationCatalog(registry: registry, entries: [
              ...entries,
              _copy(entries.first, id: 'test-visual-variant'),
            ]),
        throwsArgumentError);
  });

  test('both languages require nonblank presentation copy', () {
    for (final (english, amharic) in [
      ('', 'ፊደል'),
      ('Game', '  '),
      ('\n', 'ፊደል')
    ]) {
      expect(() => GamePresentationText(english: english, amharic: amharic),
          throwsFormatException);
    }
  });

  test('adventure destinations construct only the existing localized widgets',
      () {
    final catalog = currentGamePresentationCatalog(GameRegistry.current);
    for (final amharic in [false, true]) {
      final train = (catalog.require('family-train').destination
              as AdventureGameDestination)
          .build(amharic: amharic) as FamilyTrainScreen;
      final practice = (catalog.require('personalized-practice').destination
              as AdventureGameDestination)
          .build(amharic: amharic) as PersonalizedPractice;
      expect(train.amharic, amharic);
      expect(practice.amharic, amharic);
    }
    // Constructing a Widget neither creates its State nor starts an assessed round.
    expect(catalog.require('word-builder').destination,
        isNot(isA<AdventureGameDestination>()));
  });

  test(
      'provider follows the existing registry override and extensions fail closed',
      () {
    final current = ProviderContainer();
    addTearDown(current.dispose);
    expect(
        current.read(gamePresentationCatalogProvider).adventures, hasLength(2));
    final registry =
        GameRegistry([...GameRegistry.current.definitions.values, _variant()]);
    expect(() => currentGamePresentationCatalog(registry), throwsArgumentError);
    final unpresented = ProviderContainer(overrides: [
      gameRegistryProvider.overrideWithValue(registry),
    ]);
    addTearDown(unpresented.dispose);
    expect(() => unpresented.read(gamePresentationCatalogProvider),
        throwsArgumentError);
    var builds = 0;
    final entries =
        currentGamePresentationCatalog(GameRegistry.current).entries;
    final variant = _copy(entries[1], id: 'test-visual-variant', destination:
        AdventureGameDestination(createWidget: ({required amharic}) {
      builds++;
      return Text(amharic ? 'ልምምድ' : 'Existing task variant');
    }));
    final extended = ProviderContainer(overrides: [
      gameRegistryProvider.overrideWithValue(registry),
      gamePresentationCatalogProvider.overrideWith((ref) =>
          GamePresentationCatalog(
              registry: ref.watch(gameRegistryProvider),
              entries: [...entries, variant])),
    ]);
    addTearDown(extended.dispose);
    final catalog = extended.read(gamePresentationCatalogProvider);
    expect(catalog.adventures.last, same(variant));
    expect(catalog.require('test-visual-variant'), same(variant));
    expect(registry.require('test-visual-variant').activity,
        GameRegistry.current.require('detective').activity);
    expect(builds, 0,
        reason: 'Catalog construction and selection do not launch a game');
  });
}
