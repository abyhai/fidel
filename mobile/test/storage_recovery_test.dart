@TestOn('vm')
library;

import 'support/unlock_grown_up.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/progress/mastery.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:fidel_kids/features/profiles/learning_report_screen.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'support/fault_learning_repository.dart';

class _SavedAttempt {
  _SavedAttempt(LearningAttempt attempt)
      : id = attempt.id,
        profileId = attempt.learnerId,
        glyph = (VersionedFidelCatalog.current.resolve(attempt.item)
                as FidelGlyphDefinition)
            .glyph,
        assisted = attempt.result.assistance != AssistanceLevel.none,
        correct = attempt.result.correct;
  final String id, profileId, glyph;
  final bool assisted, correct;
}

/// Assertions inspect production SQLite rows and assessed envelopes.
class _LearningStore {
  _LearningStore(this.path);
  final String path;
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

  List<ChildProfile> get profiles => rows(
          'SELECT * FROM profiles ORDER BY position')
      .map((row) =>
          ChildProfile.fromJson({'id': row['id'], 'ageBand': row['age_band']}))
      .toList();
  // The deterministic due fixture has zero attempts, not observed progress.
  Map<String, Map<String, Mastery>> get mastery {
    final result = <String, Map<String, Mastery>>{};
    for (final row in rows('SELECT * FROM mastery WHERE attempts > 0')) {
      result.putIfAbsent(
              row['profile_id']! as String, () => {})[row['glyph']! as String] =
          Mastery(
              attempts: row['attempts']! as int,
              correct: row['correct']! as int,
              streak: row['streak']! as int,
              dueAt: row['due_ms'] == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(row['due_ms']! as int,
                      isUtc: true));
    }
    return result;
  }

  List<_SavedAttempt> get savedAttempts => [
        for (final row in rows(
            "SELECT payload FROM learning_sessions WHERE record_type = 'session' ORDER BY id"))
          for (final attempt in DurableEvidenceSession.fromJson(
                  Map<String, Object?>.from(
                      jsonDecode(row['payload']! as String) as Map))
              .attempts)
            _SavedAttempt(attempt),
      ];
  void seedMatchingAggregate({required int attempts, required int correct}) {
    final database = sqlite3.open(path);
    try {
      database.execute(
          "UPDATE mastery SET attempts = ?, correct = ?, streak = 0 WHERE profile_id = 'learnerA' AND glyph = 'ሀ'",
          [attempts, correct]);
    } finally {
      database.dispose();
    }
  }
}

/// Both capabilities forward to the same real SQLite connection.
class _Connection extends FaultLearningRepository {
  _Connection(_LearningStore store)
      : super(SqliteProfileRepository(sqlite3.open(store.path)));
  bool get failWrites => failAttempt;
  set failWrites(bool value) => failAttempt = value;
}

class _RecoveryFixture {
  _RecoveryFixture(this.directory, this.temporaryRoot)
      : store = _LearningStore(p.join(directory.path, 'recovery.sqlite'));
  final Directory directory;
  final String temporaryRoot;
  final _LearningStore store;
  late final _Connection first, fresh;
  late final ProviderContainer container;
  int opens = 0;
  static Future<_RecoveryFixture> create() async {
    final directory =
        Directory.systemTemp.createTempSync('fidel_storage_recovery_');
    final fixture = _RecoveryFixture(
        directory, Directory.systemTemp.resolveSymbolicLinksSync());
    final seed = SqliteProfileRepository(sqlite3.open(fixture.store.path));
    try {
      final a = ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler);
      final b = ChildProfile(id: 'learnerB', ageBand: AgeBand.preschool);
      await seed.completeSetup(InitialJourneySetup(profile: a));
      await seed.replaceAll([a, b]);
    } finally {
      seed.close();
    }
    final database = sqlite3.open(fixture.store.path);
    try {
      // A legal zero-attempt legacy row keeps the actual due-review query stable.
      database
          .execute("INSERT INTO mastery VALUES ('learnerA', 'ሀ', 0, 0, 0, 0)");
    } finally {
      database.dispose();
    }
    fixture.first = _Connection(fixture.store);
    fixture.fresh = _Connection(fixture.store);
    fixture.container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        fixture.opens++;
        return fixture.opens == 1 ? fixture.first : fixture.fresh;
      }),
    ]);
    return fixture;
  }

  Future<void> openInitialConnection() async {
    final repository = await container.read(profileRepositoryProvider.future);
    await repository.load();
    final hydrated = Completer<void>();
    final subscription = container.listen(journeyProvider, (_, state) {
      if (!state.busy && !hydrated.isCompleted) hydrated.complete();
    }, fireImmediately: true);
    await hydrated.future;
    subscription.close();
    expect(container.read(journeyProvider).failure, isNull);
    expect(container.read(activeChildProvider), 'learnerA');
  }

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: fidelTheme(), home: home)));
    await tester.pumpAndSettle();
  }

  void dispose() {
    container.dispose();
    first.close();
    fresh.close();
    final resolved = directory.resolveSymbolicLinksSync();
    if (p.dirname(resolved) != temporaryRoot ||
        !p.basename(resolved).startsWith('fidel_storage_recovery_')) {
      throw StateError('Refusing cleanup outside the owned recovery fixture');
    }
    directory.deleteSync(recursive: true);
  }
}

Future<void> _reveal(WidgetTester tester, Finder finder,
    {double scroll = 180}) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, scroll,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder,
    {double scroll = 180}) async {
  await _reveal(tester, finder, scroll: scroll);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late _RecoveryFixture fixture;

  setUp(() async {
    fixture = await _RecoveryFixture.create();
  });
  tearDown(() => fixture.dispose());

  testWidgets('report retry replaces a cached connection that later closed',
      (tester) async {
    fixture.store.seedMatchingAggregate(attempts: 2, correct: 1);
    await fixture.openInitialConnection();
    fixture.first.unavailable = true;
    await fixture.pump(
        tester, const LearningReportScreen(profileId: 'learnerA'));
    expect(find.text('Retry report'), findsOneWidget);
    expect(fixture.opens, 1);

    await _tapVisible(tester, find.text('Retry report'));

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(find.text('Retry report'), findsNothing);
    expect(find.text('Submitted answers: 2'), findsOneWidget);
    expect(fixture.store.mastery['learnerA']!['ሀ']!.attempts, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('practice start retry reopens storage after a cached failure',
      (tester) async {
    await fixture.openInitialConnection();
    fixture.first.unavailable = true;
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    expect(find.text('Unable to load practice. Please retry.'), findsOneWidget);
    expect(fixture.opens, 1);
    expect(find.text('Find this letter'), findsNothing);

    await _tapVisible(tester, find.text('Start personalized practice'));

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(find.text('Find this letter'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(fixture.store.savedAttempts, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hinted answer retry stays bound to its original learner',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    final answer = find.widgetWithText(OutlinedButton, 'ሀ');
    final hint = find.ancestor(
        of: find.text('Hint'),
        matching: find.byWidgetPredicate((widget) => widget is TextButton));
    final staleAnswer = tester.widget<OutlinedButton>(answer).onPressed!;
    await _reveal(tester, hint);
    final staleHint = tester.widget<TextButton>(hint).onPressed!;
    // Support is committed before observing the answer. Pending transport work
    // cannot be replaced by a different answer or a newly exposed hint.
    await _tapVisible(tester, hint);
    expect(find.text('Compare the shapes carefully.'), findsOneWidget);
    fixture.first.failWrites = true;
    await _tapVisible(tester, answer);
    expect(fixture.first.attemptedProfiles, ['learnerA']);
    await _reveal(tester, find.text('Your turn is waiting. Try saving again.'),
        scroll: -180);
    expect(
        find.text('Your turn is waiting. Try saving again.'), findsOneWidget);
    await _reveal(tester, find.text('0 / 3'), scroll: -180);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(fixture.store.savedAttempts, isEmpty);
    expect(fixture.first.attemptedProfiles, ['learnerA']);
    await _reveal(tester, answer);
    expect(tester.widget<OutlinedButton>(answer).onPressed, isNull);
    await _reveal(tester, hint);
    expect(tester.widget<TextButton>(hint).onPressed, isNull);
    staleAnswer();
    staleHint();
    await tester.pumpAndSettle();
    expect(fixture.first.attemptedProfiles, ['learnerA']);
    expect(fixture.opens, 1);
    expect(
        await fixture.container
            .read(journeyProvider.notifier)
            .selectLearner('learnerB'),
        isTrue);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Retry save'), scroll: -180);
    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(fixture.fresh.attemptedProfiles, ['learnerA']);
    expect(
        fixture.fresh.attemptedCommands.single
            .matches(fixture.first.attemptedCommands.single),
        isTrue);
    expect(fixture.store.savedAttempts, hasLength(1));
    final saved = fixture.store.savedAttempts.single;
    expect(saved.profileId, 'learnerA');
    expect(saved.glyph, 'ሀ');
    expect(saved.assisted, isTrue);
    expect(fixture.store.mastery['learnerA']!['ሀ']!.attempts, 1);
    expect(fixture.store.mastery['learnerA']!['ሀ']!.streak, 0);
    expect(fixture.store.mastery['learnerB'], isNull);
    expect(fixture.first.legacyWriteCount + fixture.fresh.legacyWriteCount, 0);
    await _reveal(tester, find.text('1 / 3'), scroll: -180);
    expect(find.text('1 / 3'), findsOneWidget);
    await _reveal(tester, find.text('Next'));
    expect(find.text('Well done!'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
            .onPressed,
        isNotNull);
    expect(fixture.container.read(activeChildProvider), 'learnerB');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a failed wrong outcome is confirmed before an assisted correction',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    final correct = find.widgetWithText(OutlinedButton, 'ሀ');
    final wrong = find.byWidgetPredicate((widget) {
      if (widget is! OutlinedButton) return false;
      final child = widget.child;
      if (child is! FittedBox) return false;
      final label = child.child;
      return label is Text && label.data != 'ሀ';
    });
    expect(correct, findsOneWidget);
    expect(wrong, findsOneWidget);
    fixture.first.failWrites = true;
    await _tapVisible(tester, wrong);
    expect(
        find.text('Your turn is waiting. Try saving again.'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(fixture.store.savedAttempts, isEmpty);
    expect(fixture.store.mastery, isEmpty);
    expect(fixture.first.attemptedProfiles, ['learnerA']);
    expect(tester.widget<OutlinedButton>(correct).onPressed, isNull);
    await _tapVisible(tester, find.text('Retry save'), scroll: -180);
    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(
        fixture.fresh.attemptedCommands.single
            .matches(fixture.first.attemptedCommands.single),
        isTrue);
    expect(fixture.store.savedAttempts, hasLength(1));
    expect(fixture.store.savedAttempts.single.correct, isFalse);
    await _reveal(tester, find.text('0 / 3'), scroll: -180);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    // The exact wrong observation is retained; a new child answer is a separate
    // outcome and cannot inflate independent performance.
    await _tapVisible(tester, correct);
    expect(fixture.fresh.attemptedProfiles, ['learnerA', 'learnerA']);
    expect(fixture.store.savedAttempts, hasLength(2));
    expect(fixture.store.savedAttempts.map((attempt) => attempt.correct),
        [false, true]);
    final saved = fixture.store.savedAttempts.last;
    expect(saved.profileId, 'learnerA');
    expect(saved.glyph, 'ሀ');
    expect(saved.assisted, isTrue);
    final mastery = fixture.store.mastery['learnerA']!['ሀ']!;
    expect(mastery.attempts, 2);
    expect(mastery.correct, 1);
    expect(mastery.streak, 0);
    expect(mastery.mastered, isFalse);
    expect(fixture.store.mastery['learnerB'], isNull);
    expect(fixture.first.legacyWriteCount + fixture.fresh.legacyWriteCount, 0);
    await _reveal(tester, find.text('1 / 3'), scroll: -180);
    expect(find.text('1 / 3'), findsOneWidget);
    await _reveal(tester, find.text('Next'));
    expect(find.text('Well done!'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
            .onPressed,
        isNotNull);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed correct write keeps the same retry independent',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    final answer = find.widgetWithText(OutlinedButton, 'ሀ');
    fixture.first.failWrites = true;
    await _tapVisible(tester, answer);
    expect(
        find.text('Your turn is waiting. Try saving again.'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(fixture.store.savedAttempts, isEmpty);
    expect(fixture.store.mastery, isEmpty);
    expect(fixture.first.attemptedProfiles, ['learnerA']);
    expect(fixture.opens, 1);
    expect(tester.widget<OutlinedButton>(answer).onPressed, isNull);
    await _tapVisible(tester, find.text('Retry save'), scroll: -180);
    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(fixture.fresh.attemptedProfiles, ['learnerA']);
    expect(
        fixture.fresh.attemptedCommands.single
            .matches(fixture.first.attemptedCommands.single),
        isTrue);
    expect(fixture.store.savedAttempts, hasLength(1));
    final saved = fixture.store.savedAttempts.single;
    expect(saved.profileId, 'learnerA');
    expect(saved.glyph, 'ሀ');
    expect(saved.assisted, isFalse);
    final mastery = fixture.store.mastery['learnerA']!['ሀ']!;
    expect(mastery.attempts, 1);
    expect(mastery.correct, 1);
    expect(mastery.streak, 1);
    expect(mastery.mastered, isFalse);
    expect(fixture.store.mastery['learnerB'], isNull);
    expect(fixture.first.legacyWriteCount + fixture.fresh.legacyWriteCount, 0);
    await _reveal(tester, find.text('1 / 3'), scroll: -180);
    expect(find.text('1 / 3'), findsOneWidget);
    await _reveal(tester, find.text('Next'));
    expect(find.text('Well done!'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
            .onPressed,
        isNotNull);
    expect(fixture.container.read(activeChildProvider), 'learnerA');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a lost committed reply replays one independent outcome without double count',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const PersonalizedPractice());
    await _tapVisible(tester, find.text('Start personalized practice'));
    final answer = find.widgetWithText(OutlinedButton, 'ሀ');
    fixture.first.loseAttemptReply = true;
    await _tapVisible(tester, answer);
    expect(
        find.text('Your turn is waiting. Try saving again.'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(fixture.store.savedAttempts, hasLength(1));
    final id = fixture.store.savedAttempts.single.id;
    expect(fixture.store.mastery['learnerA']!['ሀ']!.attempts, 1);
    await _tapVisible(tester, find.text('Retry save'), scroll: -180);
    expect(fixture.opens, 2);
    expect(
        fixture.fresh.attemptedCommands.single
            .matches(fixture.first.attemptedCommands.single),
        isTrue);
    final replay =
        fixture.fresh.results.where((result) => result.attempt != null).single;
    expect(replay.replayed, isTrue);
    expect(fixture.store.savedAttempts, hasLength(1));
    expect(fixture.store.savedAttempts.single.id, id);
    expect(fixture.store.savedAttempts.single.assisted, isFalse);
    final mastery = fixture.store.mastery['learnerA']!['ሀ']!;
    expect([mastery.attempts, mastery.correct, mastery.streak], [1, 1, 1]);
    final summary = await fixture.fresh.evidenceSummary('learnerA');
    expect(
        summary.activities[LearningActivityKind.personalizedPractice]!.attempts,
        1);
    expect(fixture.first.legacyWriteCount + fixture.fresh.legacyWriteCount, 0);
    await _reveal(tester, find.text('1 / 3'), scroll: -180);
    expect(find.text('1 / 3'), findsOneWidget);
    await _reveal(tester, find.text('Next'));
    expect(find.text('Next'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'))
            .onPressed,
        isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Family retains committed choices until an explicit fresh reload',
      (tester) async {
    await fixture.openInitialConnection();
    await fixture.pump(tester, const ProfileScreen());
    expect(find.text('Explorer 1'), findsOneWidget);
    await unlockGrownUp(tester);
    fixture.first.unavailable = true;

    await _tapVisible(tester, find.text('Add child profile'));
    await _tapVisible(
        tester, find.widgetWithText(SimpleDialogOption, 'Ages 4–5'));

    expect(fixture.opens, 1);
    expect(fixture.first.closeCount, 0);
    expect(fixture.store.profiles, hasLength(2));
    expect(find.text('Explorer 1'), findsOneWidget);
    expect(find.text('Explorer 2'), findsOneWidget);
    expect(find.text('Unable to save profiles. Please retry.'), findsOneWidget);
    expect(fixture.container.read(activeChildProvider), 'learnerA');

    await _tapVisible(tester, find.text('Reload saved choices'));

    expect(fixture.opens, 2);
    expect(fixture.first.closeCount, 1);
    expect(fixture.fresh.loadCount, greaterThan(0));
    expect(fixture.store.profiles, hasLength(2));
    expect(find.text('Reload saved choices'), findsNothing);
    expect(fixture.container.read(activeChildProvider), 'learnerA');

    await _tapVisible(tester, find.text('Add child profile'));
    await _tapVisible(
        tester, find.widgetWithText(SimpleDialogOption, 'Ages 4–5'));

    expect(fixture.opens, 2);
    expect(fixture.store.profiles, hasLength(3));
    expect(find.text('Explorer 3'), findsOneWidget);
    expect(find.text('Unable to save profiles. Please retry.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
