@TestOn('vm')
library;

import 'support/unlock_grown_up.dart';

import 'dart:async';
import 'dart:io';

import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/evidence_providers.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:fidel_kids/features/home/adventure_home.dart';
import 'package:fidel_kids/features/journey/companion_picker.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'support/fault_learning_repository.dart';

/// Shared fault controls retain both production repository capabilities.
class _ControlledConnection extends FaultLearningRepository {
  _ControlledConnection(super.delegate);
}

class _ControllerFixture {
  _ControllerFixture(this.directory, this.temporaryRoot)
      : path = p.join(directory.path, 'journey.sqlite') {
    container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        opens++;
        if (failFirstOpen && opens == 1) {
          throw StateError('Synthetic initial storage failure');
        }
        final connection =
            _ControlledConnection(SqliteProfileRepository(sqlite3.open(path)));
        connections.add(connection);
        return connection;
      }),
    ]);
  }

  final Directory directory;
  final String temporaryRoot;
  final String path;
  late final ProviderContainer container;
  final connections = <_ControlledConnection>[];
  bool failFirstOpen = false;
  int opens = 0;

  JourneyController get controller => container.read(journeyProvider.notifier);
  JourneyState get state => container.read(journeyProvider);

  static Future<_ControllerFixture> create() async {
    final temporaryRoot = Directory.systemTemp.resolveSymbolicLinksSync();
    final directory =
        Directory.systemTemp.createTempSync('fidel_controller_recovery_');
    final fixture = _ControllerFixture(directory, temporaryRoot);
    final seed = SqliteProfileRepository(sqlite3.open(fixture.path));
    try {
      final a = ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler);
      final b = ChildProfile(id: 'learnerB', ageBand: AgeBand.preschool);
      await seed.completeSetup(
          InitialJourneySetup(profile: a, companion: JourneyCompanion.tera));
      await seed.replaceAll([a, b]);
      await seed.recordAttempt(a.id, 'ሀ',
          correctAnswer: true, assisted: true, now: DateTime.utc(2026));
    } finally {
      seed.close();
    }
    return fixture;
  }

  List<Map<String, Object?>> rows(String query) {
    final database = sqlite3.open(path);
    try {
      return database
          .select(query)
          .map((row) => Map<String, Object?>.from(row))
          .toList();
    } finally {
      database.dispose();
    }
  }

  void dispose() {
    container.dispose();
    for (final connection in connections) {
      connection.close();
    }
    final resolved = directory.resolveSymbolicLinksSync();
    if (p.dirname(resolved) != temporaryRoot ||
        !p.basename(resolved).startsWith('fidel_controller_recovery_')) {
      throw StateError('Refusing cleanup outside the owned fixture root');
    }
    directory.deleteSync(recursive: true);
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder finder,
    {double scroll = 180}) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, scroll,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late _ControllerFixture fixture;

  setUp(() async {
    fixture = await _ControllerFixture.create();
  });
  tearDown(() => fixture.dispose());

  test('first-open failure retries against saved data without a reset',
      () async {
    fixture.failFirstOpen = true;
    await fixture.controller.ready;
    expect(fixture.state.busy, isFalse);
    expect(fixture.state.failure, JourneyFailure.opening);
    expect(fixture.state.snapshot, isNull);
    expect(fixture.opens, 1);

    expect(await fixture.controller.retry(), isTrue);

    expect(fixture.opens, 2);
    expect(fixture.state.failure, isNull);
    expect(fixture.state.snapshot!.profiles.map((profile) => profile.id),
        ['learnerA', 'learnerB']);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(fixture.state.snapshot!.activeLearnerPreferences!.companion,
        JourneyCompanion.tera);
    expect(fixture.rows('SELECT attempts, streak FROM mastery'), [
      {'attempts': 1, 'streak': 0},
    ]);
  });

  test('a pending preference write keeps the last committed journey visible',
      () async {
    await fixture.controller.ready;
    final previous = fixture.state.snapshot!;
    final connection = fixture.connections.single;
    connection.patchBarrier = Completer<void>();
    connection.patchEntered = Completer<void>();

    final saving = fixture.controller
        .preferences(const AppPreferencesPatch(language: AppLanguage.am));
    await connection.patchEntered!.future;

    expect(fixture.state.busy, isTrue);
    expect(fixture.state.snapshot, same(previous));
    expect(fixture.state.snapshot!.preferences.language, AppLanguage.en);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(
        fixture.rows('SELECT language FROM app_preferences').single['language'],
        'en');
    connection.patchBarrier!.complete();

    expect(await saving, isTrue);
    expect(fixture.state.busy, isFalse);
    expect(fixture.state.failure, isNull);
    expect(fixture.state.snapshot!.preferences.language, AppLanguage.am);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(
        fixture.rows('SELECT language FROM app_preferences').single['language'],
        'am');
  });

  test('failed preferences retain committed choices until fresh explicit retry',
      () async {
    await fixture.controller.ready;
    final previous = fixture.state.snapshot!;
    final first = fixture.connections.single;
    first.failPatch = true;

    expect(
        await fixture.controller
            .preferences(const AppPreferencesPatch(language: AppLanguage.am)),
        isFalse);

    expect(fixture.state.busy, isFalse);
    expect(fixture.state.failure, JourneyFailure.saving);
    expect(fixture.state.snapshot, same(previous));
    expect(fixture.state.snapshot!.preferences.language, AppLanguage.en);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(fixture.opens, 1);
    expect(
        fixture.rows('SELECT language FROM app_preferences').single['language'],
        'en');

    expect(await fixture.controller.retry(), isTrue);

    expect(fixture.opens, 2);
    expect(first.closeCount, 1);
    expect(fixture.state.failure, isNull);
    expect(fixture.state.snapshot!.preferences.language, AppLanguage.en);
    expect(fixture.state.snapshot!.profiles, hasLength(2));
    expect(fixture.rows('SELECT attempts, streak FROM mastery'), [
      {'attempts': 1, 'streak': 0},
    ]);
    expect(
        await fixture.controller
            .preferences(const AppPreferencesPatch(language: AppLanguage.am)),
        isTrue);
    expect(fixture.opens, 2);
    expect(fixture.state.snapshot!.preferences.language, AppLanguage.am);
  });

  test('a missing saved learner clears selection without choosing a sibling',
      () async {
    final database = sqlite3.open(fixture.path);
    try {
      database.execute('PRAGMA foreign_keys = OFF');
      database
          .execute("UPDATE app_preferences SET active_profile_id = 'missing'");
    } finally {
      database.dispose();
    }

    await fixture.controller.ready;

    expect(fixture.state.failure, isNull);
    expect(fixture.state.snapshot!.profiles, hasLength(2));
    expect(fixture.container.read(activeChildProvider), isNull);
    expect(
        fixture
            .rows('SELECT active_profile_id FROM app_preferences')
            .single['active_profile_id'],
        isNull);
    expect(await fixture.controller.selectLearner('learnerB'), isTrue);
    expect(fixture.container.read(activeChildProvider), 'learnerB');
  });

  test('deleting the active learner requires explicit selection afterward',
      () async {
    await fixture.controller.ready;

    expect(
        await fixture.controller.profiles((profiles) =>
            profiles.where((profile) => profile.id != 'learnerA').toList()),
        isTrue);

    expect(fixture.state.snapshot!.profiles.single.id, 'learnerB');
    expect(fixture.container.read(activeChildProvider), isNull);
    expect(fixture.state.snapshot!.preferences.setupComplete, isTrue);
    expect(fixture.state.snapshot!.learnerPreferences.keys, ['learnerB']);
    expect(fixture.rows('SELECT * FROM mastery'), isEmpty);
    expect(await fixture.controller.selectLearner('learnerB'), isTrue);
    expect(fixture.container.read(activeChildProvider), 'learnerB');
    expect(fixture.state.failure, isNull);
  });

  testWidgets('a stale Home retry cannot reopen storage during a pending save',
      (tester) async {
    await fixture.controller.ready;
    final connection = fixture.connections.single;
    connection.failReport = true;
    await tester.pumpWidget(UncontrolledProviderScope(
        container: fixture.container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
    final retry = find.widgetWithText(TextButton, 'Retry');
    if (retry.evaluate().isEmpty) {
      await tester.scrollUntilVisible(retry, 180,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
    }
    expect(retry, findsOneWidget);
    final staleRetry = tester
        .widget<AdventureHome>(find.byType(AdventureHome))
        .onRetryRecommendation!;
    connection.patchBarrier = Completer<void>();
    connection.patchEntered = Completer<void>();
    final saving = fixture.controller
        .preferences(const AppPreferencesPatch(soundEnabled: false));
    await connection.patchEntered!.future;
    await tester.pump();

    expect(fixture.state.busy, isTrue);
    expect(tester.widget<TextButton>(retry).onPressed, isNull);
    expect(
        tester
            .widget<AdventureHome>(find.byType(AdventureHome))
            .onRetryRecommendation,
        isNull);
    staleRetry();
    expect(await fixture.controller.retry(reopen: true), isFalse);
    await tester.pump();
    expect(fixture.opens, 1);
    expect(connection.closeCount, 0);
    expect(fixture.state.busy, isTrue);
    expect(
        fixture
            .rows('SELECT sound_enabled FROM app_preferences')
            .single['sound_enabled'],
        1);

    connection.patchBarrier!.complete();
    expect(await saving, isTrue);
    await tester.pumpAndSettle();
    expect(fixture.opens, 1);
    expect(connection.closeCount, 0);
    expect(fixture.state.failure, isNull);
    expect(fixture.state.snapshot!.preferences.soundEnabled, isFalse);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'pending assessed writes reject settings, reopen and stale game callbacks',
      (tester) async {
    await fixture.controller.ready;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: fixture.container,
      child:
          MaterialApp(theme: fidelTheme(), home: const PersonalizedPractice()),
    ));
    await tester.pumpAndSettle();
    final start =
        find.widgetWithText(FilledButton, 'Start personalized practice');
    final staleStart = tester.widget<FilledButton>(start).onPressed!;
    await _tapVisible(tester, start);
    final target = tester
        .widget<Text>(find.byWidgetPredicate(
            (widget) => widget is Text && widget.style?.fontSize == 92))
        .data!;
    final answer = find.widgetWithText(OutlinedButton, target);
    final staleAnswer = tester.widget<OutlinedButton>(answer).onPressed!;
    final connection = fixture.connections.single;
    connection.commandBarrier = Completer<void>();
    connection.commandEntered = Completer<void>();
    await tester.ensureVisible(answer);
    await tester.pumpAndSettle();
    await tester.tap(answer);
    await tester.pump();
    expect(connection.commandEntered!.isCompleted, isTrue);
    expect(connection.inFlightEvidence, 1);
    expect(fixture.container.read(learningStorageBusyProvider), isTrue);
    expect(fixture.state.busy, isFalse);
    expect(
        await fixture.controller
            .preferences(const AppPreferencesPatch(soundEnabled: false)),
        isFalse);
    expect(await fixture.controller.selectLearner('learnerB'), isFalse);
    expect(await fixture.controller.retry(reopen: true), isFalse);
    expect(fixture.container.read(learningStorageReopenerProvider)(), isFalse);
    staleStart();
    staleAnswer();
    await tester.pump();
    expect(fixture.opens, 1);
    expect(connection.closeCount, 0);
    expect(connection.attemptedCommands, hasLength(1));
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(fixture.rows('SELECT attempts FROM mastery').single['attempts'], 1);
    expect(
        fixture
            .rows('SELECT sound_enabled FROM app_preferences')
            .single['sound_enabled'],
        1);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    connection.commandBarrier!.complete();
    await tester.pumpAndSettle();
    expect(connection.inFlightEvidence, 0);
    expect(connection.closedWhileEvidenceInFlight, isFalse);
    expect(connection.closeCount, 0);
    expect(connection.legacyWriteCount, 0);
    expect(fixture.container.read(learningStorageBusyProvider), isFalse);
    expect(
        (await connection.evidenceSummary('learnerA'))
            .activities
            .values
            .single
            .attempts,
        1);
    expect(fixture.rows('SELECT attempts FROM mastery').single['attempts'], 2);
    expect(find.text('1 / 3'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Next'), 180,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Next'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
            .onPressed,
        isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('retained practice retries cannot close a pending Family save',
      (tester) async {
    await fixture.controller.ready;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: fixture.container,
      child:
          MaterialApp(theme: fidelTheme(), home: const PersonalizedPractice()),
    ));
    await tester.pumpAndSettle();
    final start =
        find.widgetWithText(FilledButton, 'Start personalized practice');
    final staleStart = tester.widget<FilledButton>(start).onPressed!;
    await _tapVisible(tester, start);
    final target = tester
        .widget<Text>(find.byWidgetPredicate(
            (widget) => widget is Text && widget.style?.fontSize == 92))
        .data!;
    final answer = find.widgetWithText(OutlinedButton, target);
    final staleAnswer = tester.widget<OutlinedButton>(answer).onPressed!;
    fixture.connections.single.failAttempt = true;

    await _tapVisible(tester, answer);
    expect(
        find.text('Your turn is waiting. Try saving again.'), findsOneWidget);
    expect(fixture.connections.single.attemptedCommands, hasLength(1));
    final staleRetry = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Retry save'))
        .onPressed!;
    expect(find.text('0 / 3'), findsOneWidget);
    expect(fixture.rows('SELECT attempts FROM mastery').single['attempts'], 1);
    await _tapVisible(tester, find.byTooltip('Family profiles'));
    await unlockGrownUp(tester);
    // Practice's failed write is independent of JourneyState. This explicit
    // reload models the grown-up reopening the saved Family choices.
    expect(await fixture.controller.retry(reopen: true), isTrue);
    await tester.pumpAndSettle();
    expect(fixture.opens, 2);
    expect(fixture.connections.first.closeCount, 1);
    final fresh = fixture.connections.last;
    fresh.patchBarrier = Completer<void>();
    fresh.patchEntered = Completer<void>();
    final saving = fixture.controller
        .preferences(const AppPreferencesPatch(soundEnabled: false));
    await fresh.patchEntered!.future;
    await tester.pump();

    await tester.pageBack();
    await tester.pump(const Duration(milliseconds: 350));
    expect(fixture.state.busy, isTrue);
    await tester.ensureVisible(answer);
    await tester.pump();
    expect(tester.widget<OutlinedButton>(answer).onPressed, isNull);
    await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Retry save'), -180,
        scrollable: find.byType(Scrollable).first);
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Retry save'))
            .onPressed,
        isNull);
    staleStart();
    staleAnswer();
    staleRetry();
    await tester.pump();
    expect(fixture.opens, 2);
    expect(fresh.closeCount, 0);
    expect(fixture.state.busy, isTrue);
    await tester.scrollUntilVisible(find.text('0 / 3'), -180,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(fixture.rows('SELECT attempts FROM mastery').single['attempts'], 1);

    fresh.patchBarrier!.complete();
    expect(await saving, isTrue);
    await tester.pumpAndSettle();
    expect(fixture.state.snapshot!.preferences.soundEnabled, isFalse);
    await tester.scrollUntilVisible(answer, 180,
        scrollable: find.byType(Scrollable).first);
    // A pending assessed observation remains frozen even after settings finish.
    // Its explicit retry confirms that exact command before new answers unlock.
    expect(tester.widget<OutlinedButton>(answer).onPressed, isNull);
    await _tapVisible(tester, find.text('Retry save'), scroll: -180);
    expect(
        fixture.connections.last.attemptedCommands.single
            .matches(fixture.connections.first.attemptedCommands.single),
        isTrue);
    final rows = fixture.rows('SELECT profile_id, attempts, correct, streak '
        'FROM mastery');
    expect(rows.every((row) => row['profile_id'] == 'learnerA'), isTrue);
    expect(rows.fold<int>(0, (sum, row) => sum + (row['attempts'] as int)), 2);
    expect(rows.fold<int>(0, (sum, row) => sum + (row['correct'] as int)), 2);
    expect(rows.where((row) => row['streak'] == 1), hasLength(1));
    await tester.scrollUntilVisible(find.text('1 / 3'), -180,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Next'), 180,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Next'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
            .onPressed,
        isNotNull);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(
        fixture.connections.every((connection) =>
            !connection.closedWhilePreferenceInFlight &&
            connection.legacyWriteCount == 0),
        isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Family clears selection and companion errors after fresh retries',
      (tester) async {
    await fixture.controller.ready;
    fixture.connections.single.failSelect = true;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: fixture.container,
      child: MaterialApp(theme: fidelTheme(), home: const ProfileScreen()),
    ));
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('Explorer 2'));
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(
        find.text(
            'We could not confirm the switch. Saved answers stay. Try again.'),
        findsOneWidget);
    expect(fixture.opens, 1);
    await _tapVisible(
        tester, find.byKey(const ValueKey('learner-switch-retry')));
    expect(fixture.opens, 2);
    expect(fixture.container.read(activeChildProvider), 'learnerB');
    expect(
        find.text(
            'We could not confirm the switch. Saved answers stay. Try again.'),
        findsNothing);

    await unlockGrownUp(tester);
    final companion = find.descendant(
        of: find.byType(CompanionPicker).last, matching: find.text('Anbessa'));
    expect(fixture.state.snapshot!.learnerPreferences['learnerB']!.companion,
        JourneyCompanion.buna);
    fixture.connections.last.failCompanion = true;
    await _tapVisible(tester, companion);
    expect(fixture.state.snapshot!.learnerPreferences['learnerB']!.companion,
        JourneyCompanion.buna);
    expect(
        find.text('Unable to save your choice. Please retry.'), findsOneWidget);
    expect(fixture.opens, 2);
    await _tapVisible(tester, companion);
    expect(fixture.opens, 3);
    expect(fixture.state.snapshot!.learnerPreferences['learnerB']!.companion,
        JourneyCompanion.anbessa);
    expect(
        find.text('Unable to save your choice. Please retry.'), findsNothing);
    expect(fixture.container.read(activeChildProvider), 'learnerB');
    expect(fixture.rows('SELECT attempts, streak FROM mastery'), [
      {'attempts': 1, 'streak': 0},
    ]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
