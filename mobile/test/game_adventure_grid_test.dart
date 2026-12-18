import 'package:fidel_kids/core/design/fidel_icon.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/framework/game_registry.dart';
import 'package:fidel_kids/features/games/presentation/game_adventure_grid.dart';
import 'package:fidel_kids/features/games/presentation/game_presentation_catalog.dart';
import 'package:fidel_kids/features/games/presentation/game_presentation_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _card(String id) => find.byKey(ValueKey('game-adventure-$id'));

Future<void> _pump(
  WidgetTester tester, {
  required GamePresentationCatalog catalog,
  required ValueChanged<GamePresentation>? onOpen,
  bool amharic = false,
  double textScale = 1,
}) async {
  await tester.pumpWidget(MaterialApp(
    theme: fidelTheme(),
    builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!),
    home: Scaffold(
        body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child:
          GameAdventureGrid(catalog: catalog, amharic: amharic, onOpen: onOpen),
    )),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'wide grid keeps Train then Practice, two columns and original card styling',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(820, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final catalog = currentGamePresentationCatalog(GameRegistry.current);
    GamePresentation? opened;
    await _pump(tester, catalog: catalog, onOpen: (entry) => opened = entry);
    final train = _card('family-train');
    final practice = _card('personalized-practice');
    expect(tester.getTopLeft(train).dy, tester.getTopLeft(practice).dy);
    expect(
        tester.getTopLeft(train).dx, lessThan(tester.getTopLeft(practice).dx));
    expect(tester.getSize(train).width, 378);
    expect(tester.getSize(practice).width, 378);
    expect(find.text('Family Train'), findsOneWidget);
    expect(find.text('My practice'), findsOneWidget);
    expect(find.text('Fidel Detective'), findsNothing);
    expect(find.text('Reading Academy'), findsNothing);
    expect(
        tester
            .widgetList<FidelIcon>(find.byType(FidelIcon))
            .map((icon) => icon.type),
        [FidelIconType.train, FidelIconType.leaf]);
    final backgrounds = tester
        .widgetList<Container>(find.byType(Container))
        .map((container) => container.decoration)
        .whereType<BoxDecoration>()
        .where((decoration) =>
            decoration.borderRadius == BorderRadius.circular(18))
        .map((decoration) => decoration.color);
    expect(backgrounds, [FidelColors.peach, FidelColors.mint]);
    await tester.tap(practice);
    await tester.pumpAndSettle();
    expect(opened, same(catalog.require('personalized-practice')));
    expect(tester.takeException(), isNull);
  });

  for (final amharic in [false, true]) {
    testWidgets('320px2xtext preserves both localized cards, Amharic $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final catalog = currentGamePresentationCatalog(GameRegistry.current);
      final opened = <GamePresentation>[];
      await _pump(tester,
          catalog: catalog, amharic: amharic, textScale: 2, onOpen: opened.add);
      final train = _card('family-train');
      final practice = _card('personalized-practice');
      expect(tester.getSize(train).width, 272);
      expect(tester.getSize(practice).width, 272);
      expect(tester.getTopLeft(train).dx, tester.getTopLeft(practice).dx);
      expect(tester.getTopLeft(train).dy,
          lessThan(tester.getTopLeft(practice).dy));
      for (final entry in catalog.adventures) {
        final card = _card(entry.definitionId);
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        expect(
            find.text(entry.title.resolve(amharic: amharic)), findsOneWidget);
        expect(find.text(entry.subtitle.resolve(amharic: amharic)),
            findsOneWidget);
        expect(tester.getSize(card).height, greaterThanOrEqualTo(44));
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(opened, catalog.adventures);
    });
  }

  testWidgets(
      'disabled owner callback exposes disabled buttons and opens nothing',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final catalog = currentGamePresentationCatalog(GameRegistry.current);
      await _pump(tester, catalog: catalog, onOpen: null);
      for (final entry in catalog.adventures) {
        final card = _card(entry.definitionId);
        final node = tester.getSemantics(card);
        expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
        expect(node.hasFlag(SemanticsFlag.isEnabled), isFalse);
        expect(node.label, contains(entry.title.english));
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.byType(GameAdventureGrid), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'registered existing-task variant renders without consumer edits or factory side effects',
      (tester) async {
    final original = GameRegistry.current.require('detective');
    final registry = GameRegistry([
      ...GameRegistry.current.definitions.values,
      GameDefinition(
          id: 'test-visual-variant',
          activity: original.activity,
          createRound: (configuration, random, clock) => original
              .createRound(configuration, random: random, clock: clock)),
    ]);
    var builds = 0;
    final variant = GamePresentation(
      definitionId: 'test-visual-variant',
      title: GamePresentationText(
          english: 'Test task rendering', amharic: 'የሙከራ ጨዋታ'),
      subtitle: GamePresentationText(
          english: 'Existing visual matching only', amharic: 'ተመሳሳይ ፊደል ፈልግ'),
      icon: FidelIconType.search,
      color: FidelColors.lavender,
      placement: GamePlacement.playAdventure,
      destination: AdventureGameDestination(createWidget: ({required amharic}) {
        builds++;
        return Text(amharic ? 'ልምምድ' : 'Owner-built destination');
      }),
    );
    final catalog = GamePresentationCatalog(registry: registry, entries: [
      ...currentGamePresentationCatalog(GameRegistry.current).entries,
      variant,
    ]);
    GamePresentation? opened;
    await _pump(tester, catalog: catalog, onOpen: (entry) => opened = entry);
    expect(find.text('Test task rendering'), findsOneWidget);
    expect(builds, 0);
    final card = _card('test-visual-variant');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(opened, same(variant));
    expect(builds, 0,
        reason: 'The grid delegates; it never builds or navigates');
    final destination =
        (opened!.destination as AdventureGameDestination).build(amharic: false);
    expect(destination, isA<Text>());
    expect((destination as Text).data, 'Owner-built destination');
    expect(builds, 1);
    expect(find.text('Owner-built destination'), findsNothing);
    expect(original.activity, registry.require(variant.definitionId).activity);
    expect(tester.takeException(), isNull);
  });
}
