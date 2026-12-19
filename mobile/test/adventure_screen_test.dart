@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/design/fidel_scene.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/learning/evidence_providers.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/adventure/adventure_screen.dart';
import 'package:fidel_kids/features/adventure/adventure_providers.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'support/journey_app_fixture.dart';
import 'support/adventure_fixture.dart';
import 'support/fault_learning_repository.dart';

void main() {
  for (final amharic in [false, true]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets(
          'wide map keeps readable cards and original scenery proportions, Amharic $amharic, scale $textScale',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(2560, 1440));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repository = await readyJourneyRepository(amharic: amharic);
        final before = (await repository.exportArchive()).encode();
        await tester.pumpWidget(journeyApp(repository,
            child: MaterialApp(
                theme: fidelTheme(),
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(textScale),
                        disableAnimations: true),
                    child: child!),
                home: AdventureScreen(amharic: amharic))));
        await tester.pumpAndSettle();
        final mountain = find.byKey(const ValueKey('adventure-world-mountain'));
        await tester.scrollUntilVisible(mountain, 240);
        expect(
            tester
                .getSize(find.byKey(const PageStorageKey('adventure-map')))
                .width,
            lessThanOrEqualTo(1200));
        for (final world in FidelWorld.values) {
          final card = find.byKey(ValueKey('adventure-world-${world.name}'));
          final bounds = tester.getRect(card);
          expect(bounds.left, greaterThanOrEqualTo(680));
          expect(bounds.right, lessThanOrEqualTo(1880));
          expect(bounds.width, lessThan(600));
          final scene =
              find.descendant(of: card, matching: find.byType(FidelScene));
          final size = tester.getSize(scene);
          expect(size.width / size.height, closeTo(440 / 290, .001));
          expect(tester.widget<Card>(card).clipBehavior, Clip.antiAlias);
        }
        if (textScale == 1) {
          expect(
              tester.getSize(mountain).height,
              tester
                  .getSize(find.byKey(const ValueKey('adventure-world-island')))
                  .height);
        }
        expect(tester.takeException(), isNull);
        expect((await repository.exportArchive()).encode(), before);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets(
        'short landscape map keeps Explore reachable at 200%, Amharic $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 360));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = await readyJourneyRepository(amharic: amharic);
      await tester.pumpWidget(journeyApp(repository,
          child: MaterialApp(
              theme: fidelTheme(),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                      textScaler: const TextScaler.linear(2),
                      disableAnimations: true),
                  child: child!),
              home: AdventureScreen(amharic: amharic))));
      await tester.pumpAndSettle();
      final mountain = find.byKey(const ValueKey('adventure-world-mountain'));
      await tester.scrollUntilVisible(mountain, 200);
      final explore = find.descendant(
          of: mountain,
          matching:
              find.widgetWithText(TextButton, amharic ? 'ተጫወት' : 'Explore'));
      await tester.ensureVisible(explore);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(explore).bottom, lessThanOrEqualTo(360));
      await tester.tap(explore);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FamilyTrainScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets(
      'storage failure shows retry without fake zero rewards; explicit retry recovers',
      (tester) async {
    final repository = await readyJourneyRepository();
    await completeAdventure(repository, 'test-explorer');
    final fault = FaultLearningRepository(repository)..failReport = true;
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => fault),
      // This fixture owns one memory connection; backend close/reopen is
      // covered independently by the shared real-storage reward contracts.
      learningStorageReopenerProvider.overrideWithValue(() => true),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: fidelTheme(), home: const AdventureScreen(amharic: false))));
    await tester.pumpAndSettle();
    expect(find.text('Saved adventures could not be opened. Please retry.'),
        findsOneWidget);
    expect(find.text('0 earned stars'), findsNothing);
    fault.failReport = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('1 earned star'), findsOneWidget);
    expect(
        (await repository.evidenceSummary('test-explorer'))
            .activities
            .values
            .single
            .completedSessions,
        1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
      'map browsing earns nothing and completion unlocks genuine rewards',
      (tester) async {
    final repository = await readyJourneyRepository();
    final before = (await repository.evidenceSummary('test-explorer')).toJson();
    await tester.pumpWidget(journeyApp(repository,
        child: MaterialApp(
            theme: fidelTheme(), home: const AdventureScreen(amharic: false))));
    await tester.pumpAndSettle();
    expect(find.text('0 earned stars'), findsOneWidget);
    final map = find.text('Treasure Island');
    await tester.scrollUntilVisible(map, 220);
    expect(map, findsOneWidget);
    expect(
        (await repository.evidenceSummary('test-explorer')).toJson(), before);
    await completeAdventure(repository, 'test-explorer');
    ProviderScope.containerOf(tester.element(find.byType(AdventureScreen)))
        .invalidate(adventureViewProvider);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('1 earned star'), -220);
    expect(find.text('1 earned star'), findsOneWidget);
    expect(find.text('Completed today'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
    await tester.ensureVisible(find.text('Play again'));
    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();
    expect(find.byType(PersonalizedPractice), findsOneWidget);
    expect(
        (await repository.evidenceSummary('test-explorer'))
            .activities
            .values
            .single
            .completedSessions,
        1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
      'learner switch hides previous rewards and rejects stale quest action',
      (tester) async {
    final repository = await readyJourneyRepository();
    await repository.replaceAll([
      ...(await repository.load()),
      ChildProfile(id: 'second', ageBand: AgeBand.toddler)
    ]);
    await completeAdventure(repository, 'test-explorer');
    final container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repository)
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: fidelTheme(), home: const AdventureScreen(amharic: false))));
    await tester.pumpAndSettle();
    final stale = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Play again'))
        .onPressed!;
    await container.read(journeyProvider.notifier).selectLearner('second');
    await tester.pumpAndSettle();
    expect(find.text('0 earned stars'), findsOneWidget);
    expect(find.text('1 earned star'), findsNothing);
    stale();
    await tester.pumpAndSettle();
    expect(find.byType(PersonalizedPractice), findsNothing);
    expect((await repository.evidenceSummary('second')).activities, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final amharic in [false, true]) {
    testWidgets(
        'adventure map supports 320px, 200% text and reduced motion, Amharic $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = await readyJourneyRepository(amharic: amharic);
      await completeAdventure(repository, 'test-explorer');
      await tester.pumpWidget(journeyApp(repository,
          child: MaterialApp(
              theme: fidelTheme(),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                      textScaler: const TextScaler.linear(2),
                      disableAnimations: true),
                  child: child!),
              home: AdventureScreen(amharic: amharic))));
      await tester.pumpAndSettle();
      for (final text in [
        amharic ? 'የዛሬ ትንንሽ ጀብዱዎች' : 'Today’s little quests',
        amharic ? 'የስጦታ ደሴት' : 'Treasure Island',
        amharic ? 'የጀብዱ ምልክቶች' : 'Adventure badges'
      ]) {
        await tester.scrollUntilVisible(find.text(text), 220);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
