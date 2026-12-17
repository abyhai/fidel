@TestOn('vm')
library;

import 'dart:io';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

final _now = DateTime.utc(2026, 1, 1);

void _legacy(Database database, int version) {
  database.execute('''CREATE TABLE profiles (
    id TEXT PRIMARY KEY NOT NULL, age_band TEXT NOT NULL, position INTEGER NOT NULL
  )''');
  database.execute("INSERT INTO profiles VALUES ('two', 'earlyReader', 0)");
  database.execute("INSERT INTO profiles VALUES ('one', 'toddler', 1)");
  if (version == 2) {
    database.execute('''CREATE TABLE mastery (
      profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      glyph TEXT NOT NULL, attempts INTEGER NOT NULL, correct INTEGER NOT NULL,
      streak INTEGER NOT NULL, due_ms INTEGER, PRIMARY KEY(profile_id, glyph)
    )''');
    database.execute("INSERT INTO mastery VALUES ('one', 'ሀ', 3, 2, 1, ?)",
        [_now.millisecondsSinceEpoch]);
    // Legal legacy zero/unscheduled rows must not become fabricated attempts.
    database.execute("INSERT INTO mastery VALUES ('two', 'ለ', 0, 0, 0, NULL)");
  }
  database.execute('PRAGMA user_version = $version');
}

List<List<Object?>> _profileRows(Database database) => database
    .select('SELECT id, age_band, position FROM profiles ORDER BY position')
    .map((row) => [row['id'], row['age_band'], row['position']])
    .toList();

List<List<Object?>> _masteryRows(Database database) => database
    .select('SELECT * FROM mastery ORDER BY profile_id, glyph')
    .map((row) => [
          row['profile_id'],
          row['glyph'],
          row['attempts'],
          row['correct'],
          row['streak'],
          row['due_ms'],
        ])
    .toList();

void main() {
  test(
      'schema 0 creates an empty, incomplete setup without selecting a learner',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    final snapshot = await repository.loadJourney();
    expect(database.select('PRAGMA user_version').single['user_version'], 3);
    expect(snapshot.profiles, isEmpty);
    expect(snapshot.preferences.setupComplete, isFalse);
    expect(snapshot.preferences.activeProfileId, isNull);
    expect(snapshot.learnerPreferences, isEmpty);
  });

  for (final version in [1, 2]) {
    test('schema $version migrates without rewriting profiles or matching rows',
        () async {
      final database = sqlite3.openInMemory();
      _legacy(database, version);
      final profiles = _profileRows(database);
      final mastery = version == 2 ? _masteryRows(database) : const [];
      final repository = SqliteProfileRepository(database);
      addTearDown(repository.close);
      final snapshot = await repository.loadJourney();
      expect(database.select('PRAGMA user_version').single['user_version'], 3);
      expect(_profileRows(database), profiles);
      expect(_masteryRows(database), mastery);
      expect(snapshot.preferences.setupComplete, isTrue);
      expect(snapshot.preferences.activeProfileId, isNull);
      expect(snapshot.profiles.map((profile) => profile.id), ['two', 'one']);
      expect(snapshot.learnerPreferences.values.map((value) => value.companion),
          everyElement(JourneyCompanion.buna));
      if (version == 2) {
        expect((await repository.loadMastery('one', 'ሀ')).attempts, 3);
        expect((await repository.loadMastery('two', 'ለ')).attempts, 0);
        expect((await repository.loadMastery('two', 'ለ')).dueAt, isNull);
      }
    });
  }

  test('a failed schema migration rolls back DDL, version and existing rows',
      () {
    final database = sqlite3.openInMemory();
    addTearDown(database.dispose);
    _legacy(database, 2);
    final profiles = _profileRows(database);
    final mastery = _masteryRows(database);
    database.execute('CREATE TABLE app_preferences (sentinel TEXT)');
    database.execute("INSERT INTO app_preferences VALUES ('preserve')");
    expect(() => SqliteProfileRepository(database),
        throwsA(isA<SqliteException>()));
    expect(database.select('PRAGMA user_version').single['user_version'], 2);
    expect(_profileRows(database), profiles);
    expect(_masteryRows(database), mastery);
    expect(
        database.select(
            "SELECT name FROM sqlite_master WHERE name = 'learner_preferences'"),
        isEmpty);
    expect(
        database
            .select('SELECT sentinel FROM app_preferences')
            .single['sentinel'],
        'preserve');
  });

  test('corrupt legacy profiles fail without partially upgrading the database',
      () {
    final database = sqlite3.openInMemory();
    addTearDown(database.dispose);
    _legacy(database, 2);
    database
        .execute("UPDATE profiles SET age_band = 'future' WHERE id = 'one'");
    final profiles = _profileRows(database);
    final mastery = _masteryRows(database);
    expect(() => SqliteProfileRepository(database), throwsFormatException);
    expect(database.select('PRAGMA user_version').single['user_version'], 2);
    expect(_profileRows(database), profiles);
    expect(_masteryRows(database), mastery);
    expect(
        database.select(
            "SELECT name FROM sqlite_master WHERE name LIKE '%preferences'"),
        isEmpty);
  });

  test(
      'initial setup failure rolls back the learner, companion and preferences',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    database
        .execute('''CREATE TRIGGER reject_setup BEFORE UPDATE ON app_preferences
      WHEN NEW.setup_complete = 1 BEGIN SELECT RAISE(ABORT, 'test failure'); END''');
    await expectLater(
        repository.completeSetup(InitialJourneySetup(
          profile: ChildProfile(id: 'first', ageBand: AgeBand.preschool),
          language: AppLanguage.am,
          companion: JourneyCompanion.tera,
          soundEnabled: false,
          reduceMotion: true,
        )),
        throwsA(isA<SqliteException>()));
    final snapshot = await repository.loadJourney();
    expect(snapshot.profiles, isEmpty);
    expect(snapshot.learnerPreferences, isEmpty);
    expect(snapshot.preferences.toJson(), const AppPreferences().toJson());
    expect(database.select('SELECT * FROM mastery'), isEmpty);
  });

  test('a compound preference patch rolls back all fields on a later failure',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    database
        .execute('''CREATE TRIGGER reject_sound BEFORE UPDATE OF sound_enabled
      ON app_preferences BEGIN SELECT RAISE(ABORT, 'test failure'); END''');
    await expectLater(
        repository.patchAppPreferences(const AppPreferencesPatch(
            language: AppLanguage.am, soundEnabled: false, reduceMotion: true)),
        throwsA(isA<SqliteException>()));
    expect((await repository.loadJourney()).preferences.toJson(),
        const AppPreferences().toJson());
  });

  test(
      'a valid dangling active pointer is cleared durably without reassignment',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    await repository.replaceAll([
      ChildProfile(id: 'one', ageBand: AgeBand.toddler),
      ChildProfile(id: 'two', ageBand: AgeBand.earlyReader),
    ]);
    await repository.patchAppPreferences(const AppPreferencesPatch(
        language: AppLanguage.am, soundEnabled: false));
    database.execute('PRAGMA foreign_keys = OFF');
    database
        .execute("UPDATE app_preferences SET active_profile_id = 'missing'");
    database.execute('PRAGMA foreign_keys = ON');
    final snapshot = await repository.loadJourney();
    expect(snapshot.preferences.activeProfileId, isNull);
    expect(snapshot.preferences.language, AppLanguage.am);
    expect(snapshot.preferences.soundEnabled, isFalse);
    expect(snapshot.preferences.setupComplete, isTrue);
    expect(
        database
            .select('SELECT active_profile_id FROM app_preferences')
            .single['active_profile_id'],
        isNull);
    expect(snapshot.profiles.map((profile) => profile.id), ['one', 'two']);
  });

  test('a malformed active pointer fails without clearing it', () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    database.execute('PRAGMA foreign_keys = OFF');
    database
        .execute("UPDATE app_preferences SET active_profile_id = '../missing'");
    database.execute('PRAGMA foreign_keys = ON');
    await expectLater(repository.loadJourney(), throwsFormatException);
    expect(
        database
            .select('SELECT active_profile_id FROM app_preferences')
            .single['active_profile_id'],
        '../missing');
  });

  final corrupt = <String, String>{
    'future app record': 'UPDATE app_preferences SET schema_version = 2',
    'unknown language': "UPDATE app_preferences SET language = 'future'",
    'nonboolean sound': 'UPDATE app_preferences SET sound_enabled = 2',
    'missing app singleton': 'DELETE FROM app_preferences',
    'future learner record':
        'UPDATE learner_preferences SET schema_version = 2',
    'unknown companion': "UPDATE learner_preferences SET companion = 'future'",
    'missing learner preferences': 'DELETE FROM learner_preferences',
    'inconsistent setup state': 'UPDATE app_preferences SET setup_complete = 0',
  };
  for (final entry in corrupt.entries) {
    test('${entry.key} is rejected without a reset', () async {
      final database = sqlite3.openInMemory();
      final repository = SqliteProfileRepository(database);
      addTearDown(repository.close);
      await repository.replaceAll([
        ChildProfile(id: 'one', ageBand: AgeBand.preschool),
      ]);
      await repository.recordAttempt('one', 'ሀ',
          correctAnswer: true, assisted: false, now: _now);
      final mastery = _masteryRows(database);
      database.execute('PRAGMA ignore_check_constraints = ON');
      database.execute(entry.value);
      final appRows = database
          .select('SELECT * FROM app_preferences')
          .map((row) => row.values.toList())
          .toList();
      final learnerRows = database
          .select('SELECT * FROM learner_preferences')
          .map((row) => row.values.toList())
          .toList();
      await expectLater(repository.loadJourney(), throwsFormatException);
      await expectLater(
          repository.patchAppPreferences(
              const AppPreferencesPatch(soundEnabled: false)),
          throwsFormatException);
      expect(_masteryRows(database), mastery);
      expect(
          database
              .select('SELECT * FROM app_preferences')
              .map((row) => row.values.toList())
              .toList(),
          appRows);
      expect(
          database
              .select('SELECT * FROM learner_preferences')
              .map((row) => row.values.toList())
              .toList(),
          learnerRows);
    });
  }

  test('foreign keys clear active and cascade only the deleted learner',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    await repository.replaceAll([
      ChildProfile(id: 'one', ageBand: AgeBand.toddler),
      ChildProfile(id: 'two', ageBand: AgeBand.preschool),
    ]);
    await repository.selectActiveProfile('one');
    await repository.setCompanion('one', JourneyCompanion.tera);
    await repository.setCompanion('two', JourneyCompanion.anbessa);
    await repository.recordAttempt('one', 'ሀ',
        correctAnswer: true, assisted: false, now: _now);
    await repository.replaceAll([
      ChildProfile(id: 'two', ageBand: AgeBand.preschool),
    ]);
    expect(
        database
            .select('SELECT active_profile_id FROM app_preferences')
            .single['active_profile_id'],
        isNull);
    expect(
        database
            .select('SELECT profile_id FROM learner_preferences')
            .map((row) => row['profile_id']),
        ['two']);
    expect(database.select('SELECT * FROM mastery'), isEmpty);
    expect(
        (await repository.loadJourney()).learnerPreferences['two']!.companion,
        JourneyCompanion.anbessa);
  });

  test('unknown preference columns fail without silently ignoring them',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    database
        .execute('ALTER TABLE app_preferences ADD COLUMN future_field TEXT');
    database.execute("UPDATE app_preferences SET future_field = 'preserve'");
    await expectLater(repository.loadJourney(), throwsStateError);
    expect(
        database
            .select('SELECT future_field FROM app_preferences')
            .single['future_field'],
        'preserve');
    expect(database.select('PRAGMA user_version').single['user_version'], 3);
  });

  test('overflow rejection leaves legacy matching counters unchanged',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    await repository
        .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.toddler)]);
    database.execute(
        "INSERT INTO mastery VALUES ('one', 'ሀ', 9223372036854775807, 1, 1, ?)",
        [_now.millisecondsSinceEpoch]);
    final previous = _masteryRows(database);
    await expectLater(
        repository.recordAttempt('one', 'ሀ',
            correctAnswer: false, assisted: false, now: _now),
        throwsFormatException);
    expect(_masteryRows(database), previous);
  });

  test('two connections patch independent fields against the latest values',
      () async {
    final directory =
        Directory.systemTemp.createTempSync('fidel_journey_contract_');
    final temporaryRoot = Directory.systemTemp.resolveSymbolicLinksSync();
    final path = p.join(directory.path, 'profiles.sqlite');
    final first = SqliteProfileRepository(sqlite3.open(path));
    final second = SqliteProfileRepository(sqlite3.open(path));
    addTearDown(() {
      first.close();
      second.close();
      final resolved = directory.resolveSymbolicLinksSync();
      if (p.dirname(resolved) != temporaryRoot ||
          !p.basename(resolved).startsWith('fidel_journey_contract_')) {
        throw StateError('Refusing to remove a path outside the fixture');
      }
      directory.deleteSync(recursive: true);
    });
    await first
        .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.preschool)]);
    await Future.wait([
      first.patchAppPreferences(
          const AppPreferencesPatch(language: AppLanguage.am)),
      second
          .patchAppPreferences(const AppPreferencesPatch(soundEnabled: false)),
      first.patchAppPreferences(const AppPreferencesPatch(reduceMotion: true)),
      second.selectActiveProfile('one'),
    ]);
    for (final repository in [first, second]) {
      final preferences = (await repository.loadJourney()).preferences;
      expect(preferences.language, AppLanguage.am);
      expect(preferences.soundEnabled, isFalse);
      expect(preferences.reduceMotion, isTrue);
      expect(preferences.activeProfileId, 'one');
    }
  });
}
