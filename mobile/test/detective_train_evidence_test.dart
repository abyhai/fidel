@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/curriculum/fidel_catalog.dart';
import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'support/fault_learning_repository.dart';

class _GameFixture {
  _GameFixture(this.directory, this.temporaryRoot)
      : path = p.join(directory.path, 'games.sqlite') {
    container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        final connection = FaultLearningRepository(
            SqliteProfileRepository(sqlite3.open(path), clock: () => now));
        connections.add(connection);
        return connection;
      }),
      journeyClockProvider.overrideWithValue(() => now),
    ]);
  }
  final Directory directory;
  final String temporaryRoot, path;
  DateTime now = DateTime.utc(2026, 12, 17, 12);
  late final ProviderContainer container;
  final connections = <FaultLearningRepository>[];
  FaultLearningRepository get current => connections.last;

  static Future<_GameFixture> create({bool selected = true}) async {
    final root = Directory.systemTemp.resolveSymbolicLinksSync();
    final fixture = _GameFixture(
        Directory.systemTemp.createTempSync('fidel_game_evidence_'), root);
    final seed = SqliteProfileRepository(sqlite3.open(fixture.path),
        clock: () => fixture.now);
    try {
      final a = ChildProfile(id: 'learnerA', ageBand: AgeBand.preschool);
      await seed.completeSetup(InitialJourneySetup(profile: a));
      await seed.replaceAll(
          [a, ChildProfile(id: 'learnerB', ageBand: AgeBand.toddler)]);
      if (!selected) await seed.selectActiveProfile(null);
    } finally {
      seed.close();
    }
    await fixture.container.read(journeyProvider.notifier).ready;
    return fixture;
  }

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: fidelTheme(), home: Scaffold(body: child))));
    await tester.pumpAndSettle();
  }

  int rawSessionCount() {
    final database = sqlite3.open(path);
    try {
      return database
          .select('SELECT count(*) AS total FROM learning_sessions')
          .single['total'] as int;
    } finally {
      database.dispose();
    }
  }

  String onlySessionId() {
    final database = sqlite3.open(path);
    try {
      return database.select('SELECT id FROM learning_sessions').single['id']
          as String;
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
        !p.basename(resolved).startsWith('fidel_game_evidence_')) {
      throw StateError('Refusing cleanup outside owned game fixture');
    }
    directory.deleteSync(recursive: true);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 150,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _detectiveTarget(WidgetTester tester) => tester
    .widget<Text>(find.descendant(
        of: find.byType(AnimatedSwitcher), matching: find.byType(Text)))
    .data!;

Future<List<String>> _trainOrders(WidgetTester tester) async {
  final heading = find.text('Which letter comes next?');
  await tester.scrollUntilVisible(heading, 150,
      scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(heading);
  await tester.pumpAndSettle();
  expect(find.byType(OutlinedButton), findsNWidgets(7));
  final choices = tester
      .widgetList<Text>(find.descendant(
          of: find.byType(OutlinedButton), matching: find.byType(Text)))
      .map((text) => text.data!)
      .toSet();
  return FidelCatalog.families
      .firstWhere((family) => family.orders.toSet().containsAll(choices))
      .orders;
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

Finder _hintButton() => find.ancestor(
    of: find.text('Hint'),
    matching: find.byWidgetPredicate((widget) => widget is TextButton));

void main() {
  testWidgets('browsing and missing-learner starts create no assessed session',
      (tester) async {
    final fixture = await _GameFixture.create(selected: false);
    addTearDown(fixture.dispose);
    await fixture.pump(tester, const GameScreen(amharic: false));
    expect(fixture.rawSessionCount(), 0);
    await _tap(tester, find.text('Let’s play'));
    expect(find.text('Choose a learner in Family before starting.'),
        findsOneWidget);
    expect(fixture.rawSessionCount(), 0);
    await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
    expect(find.byType(OutlinedButton), findsNothing);
    expect(fixture.rawSessionCount(), 0);
    await _tap(tester, find.text('Start Family Train'));
    expect(find.text('Choose a learner in Family before starting.'),
        findsOneWidget);
    expect(fixture.rawSessionCount(), 0);
    await _unmount(tester);
  });

  testWidgets(
      'Detective retries the original wrong save before an assisted correct answer',
      (tester) async {
    final fixture = await _GameFixture.create();
    addTearDown(fixture.dispose);
    await fixture.pump(tester, const GameScreen(amharic: false));
    final staleStart = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Let’s play'))
        .onPressed!;
    await _tap(tester, find.text('Let’s play'));
    staleStart();
    await tester.pumpAndSettle();
    expect(fixture.rawSessionCount(), 1);
    final target = _detectiveTarget(tester);
    final wrong = tester
        .widgetList<Text>(find.descendant(
            of: find.byType(OutlinedButton), matching: find.byType(Text)))
        .firstWhere((text) => text.data != target)
        .data!;
    fixture.current.failAttempt = true;
    await _tap(tester, find.widgetWithText(OutlinedButton, wrong));
    expect(find.text('0 / 5'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.byType(OutlinedButton), findsNWidgets(3));
    await tester.scrollUntilVisible(find.text('Hint'), 150);
    await tester.pumpAndSettle();
    expect(
        tester
            .widgetList<OutlinedButton>(find.byType(OutlinedButton))
            .every((button) => button.onPressed == null),
        isTrue);
    expect(tester.widget<TextButton>(_hintButton()).onPressed, isNull);
    expect((await fixture.current.evidenceSummary('learnerA')).activities,
        isEmpty);
    final original = fixture.current.attemptedCommands.single;
    await _tap(tester, find.text('Retry save'));
    expect(fixture.connections, hasLength(2));
    expect(fixture.current.attemptedCommands.single.matches(original), isTrue);
    expect(find.text('Try again'), findsOneWidget);
    await _tap(tester, find.widgetWithText(OutlinedButton, target));
    expect(find.text('1 / 5'), findsOneWidget);
    final summary = (await fixture.current.evidenceSummary('learnerA'))
        .activities[LearningActivityKind.detective]!;
    expect([
      summary.attempts,
      summary.incorrect,
      summary.independentCorrect,
      summary.assistedCorrect
    ], [
      2,
      1,
      0,
      1
    ]);
    expect((await fixture.current.loadMastery('learnerA', target)).attempts, 0);
    expect(
        fixture.connections
            .every((connection) => connection.legacyWriteCount == 0),
        isTrue);
    await _unmount(tester);
  });

  testWidgets(
      'Train completion lost reply replays once and remains bound to its original learner',
      (tester) async {
    final fixture = await _GameFixture.create();
    addTearDown(fixture.dispose);
    await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
    expect(fixture.rawSessionCount(), 0);
    await _tap(tester, find.text('Start Family Train'));
    final orders = await _trainOrders(tester);
    for (final glyph in orders.take(6)) {
      await _tap(tester, find.widgetWithText(OutlinedButton, glyph));
    }
    await fixture.container
        .read(journeyProvider.notifier)
        .selectLearner('learnerB');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.text('This round belongs to Explorer 1.'), -150);
    await tester.pumpAndSettle();
    expect(find.text('This round belongs to Explorer 1.'), findsOneWidget);
    fixture.current.loseFinishReply = true;
    await _tap(tester, find.widgetWithText(OutlinedButton, orders.last));
    await tester.scrollUntilVisible(find.text('6 / 7'), -150);
    await tester.pumpAndSettle();
    expect(find.text('6 / 7'), findsOneWidget);
    expect(find.text('Train complete!'), findsNothing);
    final committed = (await fixture.current.evidenceSummary('learnerA'))
        .activities[LearningActivityKind.familyTrain]!;
    expect([committed.attempts, committed.completedSessions], [7, 1]);
    final finish = fixture.current.commands.last;
    expect(finish.kind, DurableEvidenceCommandKind.finish);
    await _tap(tester, find.text('Retry save'));
    expect(fixture.current.commands.single.matches(finish), isTrue);
    expect(fixture.current.results.single.replayed, isTrue);
    await tester.scrollUntilVisible(find.text('7 / 7'), -150);
    await tester.pumpAndSettle();
    expect(find.text('7 / 7'), findsOneWidget);
    expect(find.text('Train complete!'), findsOneWidget);
    final after = (await fixture.current.evidenceSummary('learnerA'))
        .activities[LearningActivityKind.familyTrain]!;
    expect([after.attempts, after.independentCorrect, after.completedSessions],
        [7, 7, 1]);
    expect((await fixture.current.evidenceSummary('learnerB')).activities,
        isEmpty);
    expect((await fixture.current.loadJourney()).activeProfile!.id, 'learnerB');
    expect(
        fixture.connections
            .every((connection) => connection.legacyWriteCount == 0),
        isTrue);
    await _unmount(tester);
  });

  testWidgets('Train hint is exposed only after its durable acknowledgement',
      (tester) async {
    final fixture = await _GameFixture.create();
    addTearDown(fixture.dispose);
    await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
    await _tap(tester, find.text('Start Family Train'));
    final orders = await _trainOrders(tester);
    final target = orders.first;
    final staleChoice = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, target))
        .onPressed!;
    fixture.current.barrierKind = DurableEvidenceCommandKind.hint;
    fixture.current.commandEntered = Completer<void>();
    fixture.current.commandBarrier = Completer<void>();
    await tester.scrollUntilVisible(find.text('Hint'), 150);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hint'));
    await fixture.current.commandEntered!.future;
    await tester.pump();
    expect(find.text('Next letter: $target'), findsNothing);
    expect(find.byType(OutlinedButton), findsNWidgets(7));
    expect(
        tester
            .widgetList<OutlinedButton>(find.byType(OutlinedButton))
            .every((button) => button.onPressed == null),
        isTrue);
    fixture.current.commandBarrier!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Next letter: $target'), findsOneWidget);
    expect(tester.widget<TextButton>(_hintButton()).onPressed, isNull);
    await _tap(tester, find.widgetWithText(OutlinedButton, target));
    final summary = (await fixture.current.evidenceSummary('learnerA'))
        .activities[LearningActivityKind.familyTrain]!;
    expect(
        [summary.attempts, summary.independentCorrect, summary.assistedCorrect],
        [1, 0, 1]);
    final oldCommandCount = fixture.current.commands.length;
    staleChoice();
    await tester.pumpAndSettle();
    expect(fixture.current.commands, hasLength(oldCommandCount));
    expect(tester.widget<TextButton>(_hintButton()).onPressed, isNotNull);
    await _tap(tester, find.text('Hint'));
    expect(find.text('Next letter: ${orders[1]}'), findsOneWidget);
    await _tap(tester, find.widgetWithText(OutlinedButton, orders[1]));
    expect(
        (await fixture.current.evidenceSummary('learnerA'))
            .activities[LearningActivityKind.familyTrain]!
            .assistedCorrect,
        2);
    await _unmount(tester);
  });

  testWidgets(
      'Train label follows the bound learner after sibling deletion and clears a deleted round',
      (tester) async {
    final fixture = await _GameFixture.create();
    addTearDown(fixture.dispose);
    final controller = fixture.container.read(journeyProvider.notifier);
    await controller.profiles((profiles) => [
          ...profiles,
          ChildProfile(id: 'learnerC', ageBand: AgeBand.preschool)
        ]);
    await controller.selectLearner('learnerB');
    await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
    await _tap(tester, find.text('Start Family Train'));
    final orders = await _trainOrders(tester);
    await controller.profiles((profiles) =>
        profiles.where((profile) => profile.id != 'learnerA').toList());
    await controller.selectLearner('learnerC');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.text('This round belongs to Explorer 1.'), -150,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('This round belongs to Explorer 1.'), findsOneWidget);
    expect(find.text('This round belongs to Explorer 2.'), findsNothing);
    await _tap(tester, find.widgetWithText(OutlinedButton, orders.first));
    expect(
        (await fixture.current.evidenceSummary('learnerB'))
            .activities[LearningActivityKind.familyTrain]!
            .attempts,
        1);
    expect((await fixture.current.evidenceSummary('learnerC')).activities,
        isEmpty);
    final staleAnswer = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, orders[1]))
        .onPressed!;
    await controller.profiles((profiles) =>
        profiles.where((profile) => profile.id != 'learnerB').toList());
    await tester.pumpAndSettle();
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.textContaining('This round belongs to Explorer'), findsNothing);
    final commands = fixture.current.commands.length;
    staleAnswer();
    await tester.pumpAndSettle();
    expect(fixture.current.commands, hasLength(commands));
    expect((await fixture.current.evidenceSummary('learnerC')).activities,
        isEmpty);
    expect(fixture.rawSessionCount(), 0);
    await _unmount(tester);
  });

  testWidgets(
      'expiry removes cached Train details while retaining cumulative outcomes',
      (tester) async {
    final fixture = await _GameFixture.create();
    addTearDown(fixture.dispose);
    await fixture.pump(tester, const FamilyTrainScreen(amharic: false));
    await _tap(tester, find.text('Start Family Train'));
    await _tap(
        tester,
        find.widgetWithText(
            OutlinedButton, (await _trainOrders(tester)).first));
    expect(find.text('1 / 7'), findsOneWidget);
    fixture.now = fixture.now.add(const Duration(days: 90));
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('1 / 7'), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.text('This round ended. Start a new round.'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Start Family Train'))
            .onPressed,
        isNotNull);
    final total = (await fixture.current.evidenceSummary('learnerA'))
        .activities[LearningActivityKind.familyTrain]!;
    expect(total.attempts, 1);
    expect(fixture.rawSessionCount(), 0);
    await _unmount(tester);
  });

  testWidgets(
      'Detective ends an externally advanced round and rejects its stale callbacks',
      (tester) async {
    final fixture = await _GameFixture.create();
    addTearDown(fixture.dispose);
    await fixture.pump(tester, const GameScreen(amharic: false));
    await _tap(tester, find.text('Let’s play'));
    final target = _detectiveTarget(tester);
    final staleAnswer = tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, target))
        .onPressed!;
    final external = SqliteProfileRepository(sqlite3.open(fixture.path),
        clock: () => fixture.now);
    try {
      final id = fixture.onlySessionId();
      await external.applyEvidenceCommand(DurableEvidenceCommand.beginPrompt(
          sessionId: id,
          expectedRevision: 0,
          promptId: 'slot.1',
          item: CurriculumItemReference(
              curriculumVersion: 'fidel-core-1',
              kind: CurriculumItemKind.glyph,
              itemId: VersionedFidelCatalog.glyphId(target.runes.single))));
      await external.applyEvidenceCommand(
          DurableEvidenceCommand.hint(sessionId: id, expectedRevision: 1));
    } finally {
      external.close();
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('This round ended. Start a new round.'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    expect((await fixture.current.evidenceSummary('learnerA')).activities,
        isEmpty);
    await _tap(tester, find.text('Let’s play'));
    expect(fixture.rawSessionCount(), 2);
    final commands = fixture.current.commands.length;
    staleAnswer();
    await tester.pumpAndSettle();
    expect(fixture.current.commands, hasLength(commands));
    expect(find.text('0 / 5'), findsOneWidget);
    final firstQuestion = tester
        .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, _detectiveTarget(tester)))
        .onPressed!;
    await _tap(
        tester, find.widgetWithText(OutlinedButton, _detectiveTarget(tester)));
    await _tap(tester, find.text('Next'));
    final firstQuestionCommands = fixture.current.commands.length;
    firstQuestion();
    await tester.pumpAndSettle();
    expect(fixture.current.commands, hasLength(firstQuestionCommands));
    expect(find.text('1 / 5'), findsOneWidget);
    final summary = (await fixture.current.evidenceSummary('learnerA'))
        .activities[LearningActivityKind.detective]!;
    expect(
        [summary.attempts, summary.independentCorrect, summary.assistedCorrect],
        [1, 1, 0]);
    await _unmount(tester);
  });
}
