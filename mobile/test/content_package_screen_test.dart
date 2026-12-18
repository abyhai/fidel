@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:fidel_kids/core/content/content_providers.dart';
import 'package:fidel_kids/core/content/content_storage_native.dart';
import 'package:fidel_kids/core/content/content_editor.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/features/teacher/content_package_screen.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'support/content_fixture.dart';
import 'support/journey_app_fixture.dart';

Future<void> tap(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await reveal(tester, finder);
  await tester.tap(finder.last);
  await tester.pumpAndSettle();
}

Future<void> reveal(WidgetTester tester, Finder target) async {
  final scrollable = find.byType(Scrollable).first;
  if (target.evaluate().isEmpty) {
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pump();
    // Use the outer viewport: gestures through a multi-line package field
    // would scroll its text instead of revealing the following form controls.
    for (var step = 0; step < 80 && target.evaluate().isEmpty; step++) {
      final position = tester.state<ScrollableState>(scrollable).position;
      position
          .jumpTo((position.pixels + 180).clamp(0, position.maxScrollExtent));
      await tester.pump();
    }
  }
  expect(target, findsWidgets);
  await tester.ensureVisible(target.last);
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String value) async {
  await reveal(tester, find.byType(TextField));
  await tester.enterText(find.byType(TextField), value);
  await tester.pumpAndSettle();
}

void main() {
  for (final changedPackage in [false, true]) {
    testWidgets(
        'stale ${changedPackage ? 'package' : 'learner'} selection creates no session',
        (tester) async {
      final learner = await readyJourneyRepository();
      final storage = SqliteContentStorage(sqlite3.openInMemory());
      final container = ProviderContainer(overrides: [
        learningRepositoryOpenerProvider.overrideWithValue(() async => learner),
        contentStorageOpenerProvider.overrideWithValue(() async => storage),
      ]);
      addTearDown(container.dispose);
      await container.read(journeyProvider.notifier).ready;
      final repository = await container.read(contentRepositoryProvider.future);
      final package = reviewedContentFixture();
      await repository.activate(changedPackage
          ? reviewedContentFixture(version: 2).encode()
          : package.encode());
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: fidelTheme(),
              home: PersonalizedPractice(
                  contentHash: package.contentHash,
                  lessonId: 'content.synthetic.lesson',
                  lessonLearnerId:
                      changedPackage ? 'test-explorer' : 'another-learner'))));
      await tester.pumpAndSettle();
      await tap(tester, const FidelStrings(false).message('s_469f0b3bc6f6'));
      expect(find.text(const FidelStrings(false).message('content.failed')),
          findsOneWidget);
      expect(await learner.retainedSessions('test-explorer'), isEmpty);
      expect(
          (await learner.evidenceSummary('test-explorer')).activities, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
  for (final am in [false, true]) {
    testWidgets(
        'confirmed import/rollback preserve learner history at 320px/200%, am $am',
        (tester) async {
      final learner = await readyJourneyRepository(amharic: am);
      final storage = SqliteContentStorage(sqlite3.openInMemory());
      final container = ProviderContainer(overrides: [
        learningRepositoryOpenerProvider.overrideWithValue(() async => learner),
        contentStorageOpenerProvider.overrideWithValue(() async => storage),
      ]);
      addTearDown(container.dispose);
      await container.read(journeyProvider.notifier).ready;
      final repository = await container.read(contentRepositoryProvider.future);
      await repository.activate(reviewedContentFixture().encode());
      final history = (await learner.exportArchive()).encode();
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: fidelTheme(),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!),
              home: const ContentPackageScreen())));
      await tester.pumpAndSettle();
      final strings = FidelStrings(am);
      String tr(String key) => strings.message(key);
      await reveal(
          tester, find.widgetWithText(OutlinedButton, tr('content.rollback')));
      expect(
          tester
              .widget<OutlinedButton>(
                  find.widgetWithText(OutlinedButton, tr('content.rollback')))
              .onPressed,
          isNull);
      await enter(tester, 'invalid');
      await tap(tester, tr('content.preview'));
      expect(find.text(tr('content.invalid')), findsOneWidget);
      await enter(tester, reviewedContentFixture(version: 2).encode());
      await tap(tester, tr('content.preview'));
      await tap(tester, tr('content.activate'));
      await tap(tester, tr('content.cancel'));
      expect((await repository.load()).active!.version, 1);
      await tap(tester, tr('content.activate'));
      await tap(tester, tr('content.confirm'));
      expect((await repository.load()).active!.version, 2);
      await tap(tester, tr('content.rollback'));
      await tap(tester, tr('content.confirm'));
      expect((await repository.load()).active!.version, 1);
      expect((await learner.exportArchive()).encode(), history);
      final draft = ContentEditor.run(
          'version', reviewedContentFixture().encode(),
          options: {'number': '3'}).text;
      await enter(tester, draft);
      await tap(tester, tr('content.preview'));
      await reveal(
          tester, find.widgetWithText(FilledButton, tr('content.activate')));
      expect(
          tester
              .widget<FilledButton>(
                  find.widgetWithText(FilledButton, tr('content.activate')))
              .onPressed,
          isNull);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
      'reviewed lesson hint remains assisted and package change never relabels the running round',
      (tester) async {
    final learner = await readyJourneyRepository();
    final storage = SqliteContentStorage(sqlite3.openInMemory());
    final container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async => learner),
      contentStorageOpenerProvider.overrideWithValue(() async => storage),
    ]);
    addTearDown(container.dispose);
    await container.read(journeyProvider.notifier).ready;
    final repository = await container.read(contentRepositoryProvider.future);
    final package = reviewedContentFixture();
    await repository.activate(package.encode());
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: fidelTheme(),
            home: PersonalizedPractice(
                contentHash: package.contentHash,
                lessonId: 'content.synthetic.lesson',
                lessonLearnerId: 'test-explorer'))));
    await tester.pumpAndSettle();
    await tap(tester, const FidelStrings(false).message('s_469f0b3bc6f6'));
    expect(
        (await learner.retainedSessions('test-explorer'))
            .single
            .issue
            .plannedItemCount,
        1);
    await repository.activate(reviewedContentFixture(version: 2).encode());
    await tap(tester, const FidelStrings(false).message('s_e0ff7d5aa278'));
    final hinted = (await learner.retainedSessions('test-explorer')).single;
    expect(hinted.prompt!.hintUsed, isTrue);
    final answer = find.widgetWithText(OutlinedButton, 'ሀ');
    await tester.ensureVisible(answer);
    await tester.tap(answer);
    await tester.pumpAndSettle();
    final activity = (await learner.evidenceSummary('test-explorer'))
        .activities[LearningActivityKind.personalizedPractice]!;
    expect(activity.completedSessions, 1);
    expect(activity.independentCorrect, 0);
    expect(activity.assistedCorrect, 1);
    expect(
        (await learner.retainedSessions('test-explorer'))
            .single
            .attempts
            .single
            .item
            .itemId,
        'fidel.glyph.u1200');
    expect(tester.takeException(), isNull);
  });
}
