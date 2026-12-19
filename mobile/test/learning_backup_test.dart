@TestOn('vm')
library;

import 'dart:convert';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_archive.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'support/unlock_grown_up.dart';
import 'support/journey_app_fixture.dart';

void main() {
  testWidgets(
      'confirmed restore retires mounted activities and opens a fresh journey',
      (tester) async {
    final repo = await readyJourneyRepository();
    final archive = await repo.exportArchive();
    await tester.pumpWidget(journeyApp(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Build this word'), 180,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build this word'));
    await tester.pumpAndSettle();
    expect(find.text('Leave word'), findsOneWidget);
    await tester.tap(find.byTooltip('Family profiles'));
    await tester.pumpAndSettle();
    await unlockGrownUp(tester);
    await tester.ensureVisible(find.text('Local backup and restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Local backup and restore'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), archive.encode());
    await tester.ensureVisible(find.text('Review restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace and restore'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0);
    expect(find.text('Local learning backup'), findsNothing);
    expect(await repo.retainedSessions('test-explorer'), isEmpty);
    await tester.tap(find.text('Read').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Build this word'), 180,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Build this word'), findsOneWidget);
    expect(find.text('Leave word'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test(
      'a failure after replacement begins rolls back profiles, settings and evidence',
      () async {
    final db = sqlite3.openInMemory();
    final repo = SqliteProfileRepository(db);
    addTearDown(repo.close);
    final a = ChildProfile(id: 'a', ageBand: AgeBand.preschool);
    final b = ChildProfile(id: 'b', ageBand: AgeBand.toddler);
    await repo.completeSetup(InitialJourneySetup(
        profile: a,
        language: AppLanguage.am,
        companion: JourneyCompanion.tera));
    await repo.recordAttempt(a.id, 'ሀ',
        correctAnswer: true, assisted: false, now: DateTime.utc(2026, 12, 18));
    final archive = await repo.exportArchive();
    await repo.replaceAll([a, b]);
    await repo
        .patchAppPreferences(const AppPreferencesPatch(soundEnabled: false));
    final before = (await repo.exportArchive()).encode();
    db.execute(
        "CREATE TRIGGER fail_restore BEFORE INSERT ON learning_summaries BEGIN SELECT RAISE(ABORT,'injected restore fault'); END");
    await expectLater(
        repo.restoreArchive(archive), throwsA(isA<SqliteException>()));
    expect((await repo.exportArchive()).encode(), before);
    db.execute('DROP TRIGGER fail_restore');
    await repo.restoreArchive(archive);
    expect((await repo.exportArchive()).encode(), archive.encode());
  });

  test('malformed backup mastery, binding and counts are rejected', () async {
    final repo = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repo.close);
    await repo.replaceAll([ChildProfile(id: 'a', ageBand: AgeBand.preschool)]);
    await repo.recordAttempt('a', 'ሀ',
        correctAnswer: true, assisted: false, now: DateTime.utc(2026, 12, 18));
    final text = (await repo.exportArchive()).encode();
    for (final key in ['attempts', 'correct', 'streak', 'dueMs']) {
      final raw = jsonDecode(text) as Map<String, dynamic>;
      raw['profiles'][0]['mastery'][0][key] = -1;
      if (key == 'dueMs') raw['profiles'][0]['mastery'][0][key] = 'not a date';
      expect(
          () => LearningArchive.decode(jsonEncode(raw)), throwsFormatException);
    }
    final raw = jsonDecode(text) as Map<String, dynamic>;
    raw['profiles'][0]['summary']['profileId'] = 'other';
    expect(
        () => LearningArchive.decode(jsonEncode(raw)), throwsFormatException);
  });

  testWidgets(
      'backup and age editing require the gate; invalid restore preserves learning',
      (tester) async {
    final repo = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repo.close);
    await repo.completeSetup(InitialJourneySetup(
        profile: ChildProfile(id: 'a', ageBand: AgeBand.preschool)));
    await repo.recordAttempt('a', 'ሀ',
        correctAnswer: true, assisted: false, now: DateTime.utc(2026, 12, 18));
    await tester.pumpWidget(ProviderScope(overrides: [
      profileRepositoryProvider.overrideWith((ref) async => repo)
    ], child: const MaterialApp(home: ProfileScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Local backup and restore'), findsNothing);
    expect(find.text('Edit age group: Explorer 1'), findsNothing);
    await unlockGrownUp(tester);
    await tester.ensureVisible(find.text('Edit age group: Explorer 1'));
    await tester.tap(find.text('Edit age group: Explorer 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ages 6–7'));
    await tester.pumpAndSettle();
    expect((await repo.load()).single.ageBand, AgeBand.earlyReader);
    expect((await repo.loadMastery('a', 'ሀ')).correct, 1);
    final button = find.text('Local backup and restore');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '{}');
    await tester.ensureVisible(find.text('Review restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review restore'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid or unsupported backup. Nothing was restored.'),
        findsOneWidget);
    expect((await repo.loadMastery('a', 'ሀ')).correct, 1);
  });
}
