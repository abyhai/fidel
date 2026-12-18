import 'dart:async';

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/learning/evidence_providers.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/fault_learning_repository.dart';

void main() {
  late Database database;
  late SqliteProfileRepository repository;
  late FaultLearningRepository port;
  late ProviderContainer container;
  final now = DateTime.utc(2026, 1, 1);

  Future<void> mount(WidgetTester tester,
      {bool amharic = false, double scale = 1}) async {
    database = sqlite3.openInMemory();
    repository = SqliteProfileRepository(database, clock: () => now);
    await repository.completeSetup(InitialJourneySetup(
        profile: ChildProfile(id: 'a', ageBand: AgeBand.preschool),
        language: amharic ? AppLanguage.am : AppLanguage.en));
    port = FaultLearningRepository(repository);
    container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async => port),
      journeyClockProvider.overrideWithValue(() => now),
      // These faults lose a reply or reject before commit on a healthy SQL
      // connection. Closed-connection reopening is covered by storage_recovery.
      learningStorageReopenerProvider.overrideWithValue(
          () => !container.read(learningStorageBusyProvider)),
    ]);
    addTearDown(container.dispose);
    await container.read(journeyProvider.notifier).ready;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
          theme: fidelTheme(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: true),
              child: child!),
          home: Scaffold(body: ReadingScreen(amharic: amharic))),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, 150,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder tile(String glyph) => find.widgetWithText(OutlinedButton, glyph);

  testWidgets(
      'wrong pending tile retries exactly; used callbacks add no false outcomes',
      (tester) async {
    await mount(tester);
    await tap(tester, find.text('Build this word'));
    final staleCorrect = tester.widget<OutlinedButton>(tile('ማ')).onPressed!;
    port.failAttempt = true;
    await tap(tester, tile('ር'));
    final frozen = port.attemptedCommands.single;
    expect(find.text('Word complete!'), findsNothing);
    expect(tester.widget<OutlinedButton>(tile('ማ')).onPressed, isNull);
    port.failAttempt = false;
    await tap(tester, find.text('Retry save'));
    expect(identical(port.attemptedCommands.last, frozen), isTrue);
    expect(find.text('Try again'), findsOneWidget);
    await tap(tester, tile('ማ'));
    expect(tester.widget<OutlinedButton>(tile('ማ')).onPressed, isNull);
    staleCorrect();
    await tester.pumpAndSettle();
    expect(port.attemptedCommands, hasLength(3));
    await tap(tester, tile('ር'));
    expect(find.text('Word complete!'), findsOneWidget);
    final summary = (await repository.evidenceSummary('a'))
        .activities[LearningActivityKind.wordBuilder]!;
    expect(summary.attempts, 3);
    expect(summary.incorrect, 1);
    expect(summary.assistedCorrect, 1);
    expect(summary.independentCorrect, 1);
    expect(summary.completedSessions, 1);
    expect((await repository.learningReport('a', now)).attempts, 0);
    expect(port.legacyWriteCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('word completion waits for an exact lost finish reply',
      (tester) async {
    await mount(tester);
    await tap(tester, find.text('Build this word'));
    await tap(tester, tile('ማ'));
    port.loseFinishReply = true;
    await tap(tester, tile('ር'));
    expect(find.text('Word complete!'), findsNothing);
    final finish = port.commands.last;
    expect(
        (await repository.evidenceSummary('a'))
            .activities[LearningActivityKind.wordBuilder]!
            .completedSessions,
        1);
    port.loseFinishReply = false;
    await tap(tester, find.text('Retry save'));
    expect(identical(port.commands.last, finish), isTrue);
    expect(find.text('Word complete!'), findsOneWidget);
    expect(port.attemptedCommands, hasLength(2));
    expect(
        (await repository.evidenceSummary('a'))
            .activities[LearningActivityKind.wordBuilder]!
            .attempts,
        2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'stale navigation cannot discard saving work or target the next word',
      (tester) async {
    await mount(tester);
    await tester.scrollUntilVisible(find.text('Build this word'), 150);
    await tester.ensureVisible(find.text('Build this word'));
    await tester.pumpAndSettle();
    final staleStart = tester
        .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Build this word'))
        .onPressed!;
    await tap(tester, find.text('Build this word'));
    await tester.scrollUntilVisible(find.text('Next word'), 150);
    final next = tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'Next word'))
        .onPressed!;
    final choice = tester.widget<OutlinedButton>(tile('ማ')).onPressed!;
    port.commandEntered = Completer<void>();
    port.commandBarrier = Completer<void>();
    choice();
    await tester.pump();
    await port.commandEntered!.future;
    next();
    staleStart();
    await tester.pump();
    expect(find.text('ማር'), findsOneWidget);
    expect(port.closedWhileEvidenceInFlight, isFalse);
    port.commandBarrier!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsOneWidget);
    await tap(tester, find.text('Next word'));
    choice();
    await tester.pumpAndSettle();
    expect(port.attemptedCommands, hasLength(1));
    expect(database.select('SELECT * FROM learning_sessions'), hasLength(1));
    expect(find.text('Build this word'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'category browsing, display and Story Forest create no learning evidence',
      (tester) async {
    await mount(tester);
    await tap(tester, find.text('Explore words'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Nature'));
    expect(find.text('Water'), findsOneWidget);
    await tap(tester, find.text('Next word'));
    expect(find.text('Sun'), findsOneWidget);
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Next word'))
            .onPressed,
        isNull);
    await tap(tester, find.text('Previous'));
    expect(find.text('Water'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Large'), -150);
    await tap(tester, find.text('Large'));
    await tester.scrollUntilVisible(find.text('ውሃ'), 150);
    expect(tester.widget<Text>(find.text('ውሃ')).style!.fontSize, 64);
    await tester.scrollUntilVisible(find.text('Story Forest'), -150);
    await tap(tester, find.text('Story Forest'));
    expect(find.text('Stories are growing'), findsOneWidget);
    await tap(tester, find.text('Back to words'));
    expect(find.text('Water'), findsOneWidget);
    expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
    expect(port.commands, isEmpty);
    expect((await repository.evidenceSummary('a')).activities, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('category retirement preserves a saved answer without completion',
      (tester) async {
    await mount(tester);
    await tap(tester, find.text('Build this word'));
    await tap(tester, tile('ማ'));
    await tester.scrollUntilVisible(find.text('Explore words'), -150);
    await tap(tester, find.text('Explore words'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Family'));
    expect(find.text('Mother'), findsOneWidget);
    final summary = (await repository.evidenceSummary('a'))
        .activities[LearningActivityKind.wordBuilder]!;
    expect(summary.attempts, 1);
    expect(summary.independentCorrect, 1);
    expect(summary.completedSessions, 0);
    await tap(tester, find.text('Build this word'));
    expect(database.select('SELECT * FROM learning_sessions'), hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'captured category and forest callbacks cannot discard a pending answer',
      (tester) async {
    await mount(tester);
    await tap(tester, find.text('Build this word'));
    await tester.scrollUntilVisible(find.text('Explore words'), -150);
    await tap(tester, find.text('Explore words'));
    final filter = tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Family'))
        .onSelected!;
    final forest = tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'Story Forest'))
        .onPressed!;
    await tester.scrollUntilVisible(tile('ማ'), 150);
    final answer = tester.widget<OutlinedButton>(tile('ማ')).onPressed!;
    port.commandEntered = Completer<void>();
    port.commandBarrier = Completer<void>();
    answer();
    await tester.pump();
    await port.commandEntered!.future;
    filter(true);
    forest();
    await tester.pump();
    expect(find.text('Stories are growing'), findsNothing);
    expect(port.closedWhileEvidenceInFlight, isFalse);
    port.commandBarrier!.complete();
    await tester.pumpAndSettle();
    filter(true);
    forest();
    await tester.pumpAndSettle();
    expect(port.attemptedCommands, hasLength(1));
    expect(database.select('SELECT * FROM learning_sessions'), hasLength(1));
    expect(find.text('Stories are growing'), findsNothing);
    await tester.scrollUntilVisible(find.text('Family'), -150);
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Family'))
            .selected,
        isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Story Forest requires confirmed retirement of an unfinished word',
      (tester) async {
    await mount(tester);
    await tap(tester, find.text('Build this word'));
    await tester.scrollUntilVisible(find.text('Story Forest'), -150);
    await tap(tester, find.text('Story Forest'));
    await tap(tester, find.text('Keep playing'));
    expect(find.text('Stories are growing'), findsNothing);
    await tap(tester, find.text('Story Forest'));
    await tap(tester, find.byKey(const ValueKey('round-confirm-retirement')));
    expect(find.text('Stories are growing'), findsOneWidget);
    expect(
        (await repository.evidenceSummary('a'))
                .activities[LearningActivityKind.wordBuilder]
                ?.completedSessions ??
            0,
        0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final amharic in [false, true]) {
    testWidgets(
        'active word retry and completion fit 320px at 2x text: $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await mount(tester, amharic: amharic, scale: 2);
      await tap(tester, find.text(amharic ? 'ቃሉን ሥራ' : 'Build this word'));
      port.failAttempt = true;
      await tap(tester, tile('ር'));
      port.failAttempt = false;
      await tap(tester, find.text(amharic ? 'እንደገና አስቀምጥ' : 'Retry save'));
      await tap(tester, tile('ማ'));
      await tap(tester, tile('ር'));
      expect(find.text(amharic ? 'ተጠናቋል!' : 'Word complete!'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
