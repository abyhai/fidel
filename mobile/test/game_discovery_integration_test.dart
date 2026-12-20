@TestOn('vm')
library;

import 'dart:async';

import 'package:fidel_kids/core/design/mascot.dart';
import 'package:fidel_kids/core/games/framework/game_registry.dart';
import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/evidence_providers.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence_repository.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:fidel_kids/features/games/matching_framework_providers.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:fidel_kids/features/games/presentation/game_adventure_grid.dart';
import 'package:fidel_kids/features/games/presentation/game_presentation_catalog.dart';
import 'package:fidel_kids/features/games/presentation/game_presentation_providers.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_lifecycle_widget_fixture.dart';

const _variantId = 'test-visual-variant';
final _catalogState = StateProvider<GamePresentationCatalog?>((ref) => null);

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(finder, 150,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _card(String id) => find.byKey(ValueKey('game-adventure-$id'));

GamePresentation _copy(
  GamePresentation entry, {
  String? id,
  String? english,
  String? amharic,
  String? subtitle,
  GamePlacement? placement,
  GamePresentationDestination? destination,
}) =>
    GamePresentation(
      definitionId: id ?? entry.definitionId,
      title: GamePresentationText(
          english: english ?? entry.title.english,
          amharic: amharic ?? entry.title.amharic),
      subtitle: subtitle == null
          ? entry.subtitle
          : GamePresentationText(english: subtitle, amharic: 'የሙከራ መግለጫ'),
      icon: entry.icon,
      color: entry.color,
      placement: placement ?? entry.placement,
      destination: destination ?? entry.destination,
    );

class _DiscoveryFixture {
  _DiscoveryFixture(this.storage);
  final LifecycleWidgetFixture storage;
  int destinationBuilds = 0, variantRoundBuilds = 0;
  final startEntered = Completer<void>();
  final startBarrier = Completer<void>();
  GamePresentationCatalog get catalog => storage.container.read(_catalogState)!;
  void replaceCatalog(GamePresentationCatalog value) =>
      storage.container.read(_catalogState.notifier).state = value;

  static Future<_DiscoveryFixture> create(
      {bool featured = false,
      bool pendingStart = false,
      bool amharic = false}) async {
    _DiscoveryFixture? owner;
    final original = GameRegistry.current.require('detective');
    final registry = GameRegistry([
      ...GameRegistry.current.definitions.values,
      GameDefinition(
          id: _variantId,
          activity: original.activity,
          createRound: (configuration, random, clock) {
            owner!.variantRoundBuilds++;
            return original.createRound(configuration,
                random: random, clock: clock);
          }),
    ]);
    final storage = await LifecycleWidgetFixture.create(
      age: AgeBand.toddler,
      amharic: amharic,
      registry: registry,
      extraOverrides: [
        gamePresentationCatalogProvider
            .overrideWith((ref) => ref.watch(_catalogState)!),
        if (pendingStart)
          learningEvidenceRepositoryProvider.overrideWith((ref) async {
            final current = owner!;
            if (!current.startEntered.isCompleted) {
              current.startEntered.complete();
            }
            await current.startBarrier.future;
            final repository =
                await ref.watch(profileRepositoryProvider.future);
            return repository as LearningEvidenceRepository;
          }),
      ],
    );
    owner = _DiscoveryFixture(storage);
    final captured = storage.container.read(gameRegistryProvider);
    final defaults =
        currentGamePresentationCatalog(GameRegistry.current).entries;
    final variant = _copy(
      defaults.first,
      id: _variantId,
      english:
          featured ? 'Featured matching variant' : 'Another matching adventure',
      amharic: 'የሙከራ ጨዋታ',
      placement:
          featured ? GamePlacement.playFeatured : GamePlacement.playAdventure,
      destination: featured
          ? const FeaturedGameDestination()
          : AdventureGameDestination(createWidget: ({required amharic}) {
              owner!.destinationBuilds++;
              return const Scaffold(body: Text('Variant introduction'));
            }),
    );
    owner.replaceCatalog(GamePresentationCatalog(registry: captured, entries: [
      for (final entry in defaults)
        if (featured && entry.definitionId == 'detective')
          _copy(entry,
              placement: GamePlacement.playAdventure,
              destination: AdventureGameDestination(
                  createWidget: ({required amharic}) => const Scaffold(
                      body: Text('Original matching introduction'))))
        else
          entry,
      variant,
    ]));
    return owner;
  }

  Future<void> close(WidgetTester tester) async {
    if (!startBarrier.isCompleted) startBarrier.complete();
    await storage.close(tester);
  }
}

void main() {
  testWidgets(
      'default discovery retains two adventures and opens only their introductions',
      (tester) async {
    final fixture = await LifecycleWidgetFixture.create();
    try {
      await fixture.pump(tester, const GameScreen(amharic: false));
      expect(find.text('Fidel Detective'), findsOneWidget);
      expect(
          find.byType(MascotImage), findsNWidgets(1 + LifeWorld.values.length));
      for (final world in LifeWorld.values) {
        expect(find.byKey(ValueKey('life-shortcut-${world.name}')),
            findsOneWidget);
      }
      expect(
          tester
              .widget<MascotImage>(
                  find.byKey(const ValueKey('featured-detective-mascot')))
              .mascot,
          FidelMascot.anbessa);
      await _reveal(tester, find.byType(GameAdventureGrid));
      final grid =
          tester.widget<GameAdventureGrid>(find.byType(GameAdventureGrid));
      expect(grid.catalog.adventures.map((entry) => entry.definitionId),
          ['family-train', 'personalized-practice']);
      expect(fixture.sessionCount, 0);
      expect(fixture.rounds, isEmpty);
      await _tap(tester, _card('family-train'));
      expect(find.byType(FamilyTrainScreen), findsOneWidget);
      await _reveal(tester, find.text('Start Family Train'));
      expect(fixture.sessionCount, 0);
      expect(fixture.rounds, isEmpty);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _tap(tester, _card('personalized-practice'));
      expect(find.byType(PersonalizedPractice), findsOneWidget);
      await _reveal(tester, find.text('Start personalized practice'));
      expect(fixture.sessionCount, 0);
      expect(fixture.rounds, isEmpty);
      expect((await fixture.repository.evidenceSummary('learnerA')).activities,
          isEmpty);
      expect((await fixture.repository.evidenceSummary('learnerB')).activities,
          isEmpty);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'registered matching adventure delegates its factory only on a fresh open',
      (tester) async {
    final fixture = await _DiscoveryFixture.create();
    try {
      await fixture.storage.pump(tester, const GameScreen(amharic: false));
      await _reveal(tester, _card(_variantId));
      expect(find.text('Another matching adventure'), findsOneWidget);
      expect(fixture.destinationBuilds, 0);
      expect(fixture.storage.sessionCount, 0);
      await _tap(tester, _card(_variantId));
      expect(fixture.destinationBuilds, 1);
      expect(find.text('Variant introduction'), findsOneWidget);
      expect(fixture.variantRoundBuilds, 0);
      expect(fixture.storage.sessionCount, 0);
      expect(
          fixture.storage.container
              .read(gameRegistryProvider)
              .require(_variantId)
              .activity,
          const LearningActivity(LearningActivityKind.detective));
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets('a captured grid callback cannot open a covered game view',
      (tester) async {
    final fixture = await _DiscoveryFixture.create();
    try {
      await fixture.storage.pump(tester, const GameScreen(amharic: false));
      await _reveal(tester, find.byType(GameAdventureGrid));
      final open = tester
          .widget<GameAdventureGrid>(find.byType(GameAdventureGrid))
          .onOpen!;
      final navigator = Navigator.of(tester.element(find.byType(GameScreen)));
      navigator.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Covering route'))));
      await tester.pumpAndSettle();
      open(fixture.catalog.require(_variantId));
      await tester.pumpAndSettle();
      expect(fixture.destinationBuilds, 0);
      expect(find.text('Covering route'), findsOneWidget);
      expect(find.text('Variant introduction'), findsNothing);
      expect(fixture.storage.sessionCount, 0);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'captured discovery cannot displace pending start, live round or pending finish',
      (tester) async {
    final fixture = await _DiscoveryFixture.create(pendingStart: true);
    try {
      await fixture.storage.pump(tester, const GameScreen(amharic: false));
      await _reveal(tester, find.byType(GameAdventureGrid));
      final open = tester
          .widget<GameAdventureGrid>(find.byType(GameAdventureGrid))
          .onOpen!;
      final entry = fixture.catalog.require(_variantId);
      await _reveal(tester, find.widgetWithText(FilledButton, 'Let’s play'));
      await tester.tap(find.widgetWithText(FilledButton, 'Let’s play'));
      await tester.pump();
      await fixture.startEntered.future;
      open(entry);
      await tester.pump();
      expect(fixture.destinationBuilds, 0);
      expect(fixture.storage.sessionCount, 0);
      fixture.startBarrier.complete();
      await tester.pumpAndSettle();
      expect(fixture.storage.sessionCount, 1);
      open(entry);
      await tester.pumpAndSettle();
      expect(fixture.destinationBuilds, 0);
      for (var index = 0; index < 3; index++) {
        final prompt = fixture.storage.round.currentPrompt!;
        final answer = find.widgetWithText(OutlinedButton, prompt.targetGlyph);
        if (index == 2) {
          final port = fixture.storage.repository;
          port.barrierKind = DurableEvidenceCommandKind.finish;
          port.commandEntered = Completer<void>();
          port.commandBarrier = Completer<void>();
          await _reveal(tester, answer);
          await tester.tap(answer);
          await tester.pump();
          await port.commandEntered!.future;
          open(entry);
          await tester.pump();
          expect(fixture.destinationBuilds, 0);
          expect(fixture.storage.sessionCount, 1);
          expect(
              (await port.evidenceSummary('learnerA'))
                  .activities[LearningActivityKind.detective]!
                  .completedSessions,
              0);
          port.commandBarrier!.complete();
          await tester.pumpAndSettle();
        } else {
          await _tap(tester, answer);
          await _tap(tester, find.widgetWithText(FilledButton, 'Next'));
        }
      }
      expect(fixture.destinationBuilds, 0);
      expect(find.text('Variant introduction'), findsNothing);
      final summary =
          (await fixture.storage.repository.evidenceSummary('learnerA'))
              .activities[LearningActivityKind.detective]!;
      expect([
        summary.attempts,
        summary.independentCorrect,
        summary.completedSessions
      ], [
        3,
        3,
        1
      ]);
      expect(
          fixture.storage.connections
              .every((connection) => connection.legacyWriteCount == 0),
          isTrue);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'catalog replacement rejects old grid and Start while fresh Start honors featured definition',
      (tester) async {
    final fixture = await _DiscoveryFixture.create(featured: true);
    try {
      await fixture.storage.pump(tester, const GameScreen(amharic: false));
      await _reveal(tester, find.byType(GameAdventureGrid));
      final open = tester
          .widget<GameAdventureGrid>(find.byType(GameAdventureGrid))
          .onOpen!;
      final oldCatalog = fixture.catalog;
      await _reveal(tester, find.widgetWithText(FilledButton, 'Let’s play'));
      final oldStart = tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Let’s play'))
          .onPressed!;
      fixture.replaceCatalog(GamePresentationCatalog(
          registry: fixture.storage.container.read(gameRegistryProvider),
          entries: oldCatalog.entries));
      await tester.pumpAndSettle();
      open(oldCatalog.require('family-train'));
      oldStart();
      await tester.pumpAndSettle();
      expect(find.byType(FamilyTrainScreen), findsNothing);
      expect(fixture.destinationBuilds, 0);
      expect(fixture.variantRoundBuilds, 0);
      expect(fixture.storage.rounds, isEmpty);
      expect(fixture.storage.sessionCount, 0);
      await _tap(tester, find.widgetWithText(FilledButton, 'Let’s play'));
      expect(fixture.variantRoundBuilds, 1);
      expect(fixture.storage.sessionCount, 1);
      expect(fixture.storage.round.session!.activity.kind,
          LearningActivityKind.detective);
      expect(find.text('Featured matching variant'), findsOneWidget);
      fixture.replaceCatalog(GamePresentationCatalog(
          registry: fixture.storage.container.read(gameRegistryProvider),
          entries: [
            for (final entry in fixture.catalog.entries)
              entry.definitionId == _variantId
                  ? _copy(entry, english: 'Replacement featured title')
                  : entry,
          ]));
      await tester.pumpAndSettle();
      expect(find.text('Featured matching variant'), findsOneWidget);
      expect(find.text('Replacement featured title'), findsNothing);
      expect(fixture.variantRoundBuilds, 1);
      expect(fixture.storage.sessionCount, 1);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final amharic in [false, true]) {
    testWidgets(
        'Read uses mapped bilingual header without a new route or reservation, AM $amharic',
        (tester) async {
      final fixture = await _DiscoveryFixture.create(amharic: amharic);
      try {
        fixture.replaceCatalog(GamePresentationCatalog(
            registry: fixture.storage.container.read(gameRegistryProvider),
            entries: [
              for (final entry in fixture.catalog.entries)
                entry.definitionId == 'word-builder'
                    ? _copy(entry,
                        english: 'Mapped reading title',
                        amharic: 'የሙከራ ንባብ',
                        subtitle: 'Mapped visible-copy description')
                    : entry,
            ]));
        await fixture.storage.pump(tester, ReadingScreen(amharic: amharic));
        expect(find.text(amharic ? 'የሙከራ ንባብ' : 'Mapped reading title'),
            findsOneWidget);
        expect(
            find.text(
                amharic ? 'የሙከራ መግለጫ' : 'Mapped visible-copy description'),
            findsOneWidget);
        expect(find.byType(GameAdventureGrid), findsNothing);
        expect(
            Navigator.of(tester.element(find.byType(ReadingScreen))).canPop(),
            isFalse);
        expect(fixture.storage.sessionCount, 0);
        expect(fixture.storage.rounds, isEmpty);
        expect(fixture.destinationBuilds, 0);
        expect(fixture.variantRoundBuilds, 0);
        expect(
            (await fixture.storage.repository.evidenceSummary('learnerA'))
                .activities,
            isEmpty);
      } finally {
        await fixture.close(tester);
      }
    });
  }
}
