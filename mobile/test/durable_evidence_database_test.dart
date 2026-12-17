@TestOn('vm')
library;

import 'dart:io';
import 'dart:convert';

import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'support/durable_evidence_repository_contract.dart';
import 'support/learning_repository_contract.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';

void _schemaThree(Database database) {
  database.execute('''CREATE TABLE profiles (id TEXT PRIMARY KEY NOT NULL,
      age_band TEXT NOT NULL, position INTEGER NOT NULL)''');
  database.execute("INSERT INTO profiles VALUES ('old', 'preschool', 0)");
  database.execute(
      '''CREATE TABLE mastery (profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
      glyph TEXT NOT NULL, attempts INTEGER NOT NULL, correct INTEGER NOT NULL,
      streak INTEGER NOT NULL, due_ms INTEGER, PRIMARY KEY(profile_id, glyph))''');
  database.execute(
      "INSERT INTO mastery VALUES ('old', 'ሀ', 8, 6, 2, 1767312000000)");
  database.execute("INSERT INTO mastery VALUES ('old', 'ለ', 0, 0, 0, NULL)");
  database.execute(
      '''CREATE TABLE learner_preferences (profile_id TEXT PRIMARY KEY NOT NULL
      REFERENCES profiles(id) ON DELETE CASCADE, schema_version INTEGER NOT NULL,
      companion TEXT NOT NULL)''');
  database.execute("INSERT INTO learner_preferences VALUES ('old', 1, 'tera')");
  database
      .execute('''CREATE TABLE app_preferences (id TEXT PRIMARY KEY NOT NULL,
      schema_version INTEGER NOT NULL, active_profile_id TEXT REFERENCES profiles(id) ON DELETE SET NULL,
      language TEXT NOT NULL, sound_enabled INTEGER NOT NULL, reduce_motion INTEGER NOT NULL,
      setup_complete INTEGER NOT NULL)''');
  database.execute(
      "INSERT INTO app_preferences VALUES ('app', 1, 'old', 'am', 0, 1, 1)");
  database.execute('PRAGMA user_version = 3');
}

Map<String, List<List<Object?>>> _legacyRows(Database database) => {
      for (final table in [
        'profiles',
        'mastery',
        'learner_preferences',
        'app_preferences'
      ])
        table: database
            .select('SELECT * FROM $table')
            .map((row) => row.values.toList())
            .toList(),
    };

void main() {
  registerDurableEvidenceRepositoryContract(
    backend: 'SQLite file',
    createFixture: (clock) async {
      final directory =
          Directory.systemTemp.createTempSync('fidel_evidence_contract_');
      final temporaryRoot = Directory.systemTemp.resolveSymbolicLinksSync();
      final path = p.join(directory.path, 'same-learning.sqlite');
      Future<LearningRepository> open() async =>
          SqliteProfileRepository(sqlite3.open(path), clock: clock.call);
      return LearningRepositoryFixture(
          repository: await open(),
          reopen: open,
          cleanup: () {
            if (!directory.existsSync()) return;
            final resolved = directory.resolveSymbolicLinksSync();
            if (p.dirname(resolved) != temporaryRoot ||
                !p.basename(resolved).startsWith('fidel_evidence_contract_')) {
              throw StateError(
                  'Refusing fixture cleanup outside owned temporary directory');
            }
            directory.deleteSync(recursive: true);
          });
    },
  );

  test(
      'SQLite3→4 preserves every legacy row including zero unscheduled mastery',
      () async {
    final database = sqlite3.openInMemory();
    _schemaThree(database);
    final before = _legacyRows(database);
    final repository =
        SqliteProfileRepository(database, clock: () => DateTime.utc(2026));
    addTearDown(repository.close);
    expect(database.select('PRAGMA user_version').single['user_version'], 4);
    expect(database.select('PRAGMA secure_delete').single['secure_delete'], 1);
    expect(_legacyRows(database), before);
    expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
    expect(database.select('SELECT * FROM learning_summaries'), isEmpty);
    expect((await repository.evidenceSummary('old')).activities, isEmpty);
  });

  test(
      'failed additive migration rolls back new DDL, metadata, version and legacy data',
      () {
    final database = sqlite3.openInMemory();
    addTearDown(database.dispose);
    _schemaThree(database);
    final before = _legacyRows(database);
    database.execute('CREATE TABLE learning_summaries (sentinel TEXT)');
    database.execute("INSERT INTO learning_summaries VALUES ('keep')");
    expect(() => SqliteProfileRepository(database),
        throwsA(isA<SqliteException>()));
    expect(database.select('PRAGMA user_version').single['user_version'], 3);
    expect(_legacyRows(database), before);
    expect(
        database.select(
            "SELECT name FROM sqlite_master WHERE name = 'evidence_meta'"),
        isEmpty);
    expect(
        database.select('SELECT * FROM learning_summaries').single['sentinel'],
        'keep');
  });

  for (final table in ['learning_summaries', 'mastery']) {
    test(
        '$table failure rolls back attempt, receipt, session and all projections',
        () async {
      final database = sqlite3.openInMemory();
      final clock = EvidenceTestClock();
      final repository = SqliteProfileRepository(database, clock: clock.call);
      addTearDown(repository.close);
      await repository
          .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.preschool)]);
      final issued = await repository.issueEvidenceSession(SessionIssueCommand(
          ticket: await repository.prepareEvidenceSession('one'),
          activity:
              const LearningActivity(LearningActivityKind.personalizedPractice),
          curriculumVersion: 'fidel-core-1',
          plannedItemCount: 1));
      final begun = (await repository.applyEvidenceCommand(
              DurableEvidenceCommand.beginPrompt(
                  sessionId: issued.session.id,
                  expectedRevision: 0,
                  promptId: 'one',
                  item: evidenceTestGlyph)))
          .next;
      final command = DurableEvidenceCommand.attempt(
          sessionId: begun.session.id,
          expectedRevision: begun.session.revision,
          correct: true,
          occurredAt: clock.now);
      database.execute(
          "CREATE TRIGGER fail_write BEFORE INSERT ON $table BEGIN SELECT RAISE(ABORT, 'fixture failure'); END");
      await expectLater(repository.applyEvidenceCommand(command),
          throwsA(isA<SqliteException>()));
      expect((await repository.loadEvidenceSession(begun.session.id)).toJson(),
          begun.toJson());
      expect((await repository.loadMastery('one', 'ሀ')).attempts, 0);
      expect((await repository.evidenceSummary('one')).activities, isEmpty);
      database.execute('DROP TRIGGER fail_write');
      final committed = await repository.applyEvidenceCommand(command);
      expect(committed.replayed, isFalse);
      expect((await repository.applyEvidenceCommand(command)).replayed, isTrue);
      expect((await repository.loadMastery('one', 'ሀ')).attempts, 1);
    });
  }

  test(
      'expired rejected read commits pruning and keeps only unlinked issuance fence',
      () async {
    final database = sqlite3.openInMemory();
    final clock = EvidenceTestClock();
    final repository = SqliteProfileRepository(database, clock: clock.call);
    addTearDown(repository.close);
    await repository
        .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.toddler)]);
    final ticket = await repository.prepareEvidenceSession('one');
    clock.now = clock.now.add(const Duration(days: 90));
    await expectLater(repository.loadEvidenceSession(ticket.sessionId),
        throwsA(isA<EvidenceExpired>()));
    expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
    await repository.replaceAll([]);
    expect(database.select('SELECT * FROM learner_incarnations'), isEmpty);
    final payload = database
        .select('SELECT payload FROM evidence_meta')
        .single['payload'] as String;
    expect(payload, isNot(contains('one')));
    expect(payload, contains('lastSessionOrdinal'));
  });

  test('corrupt expired detail fails closed without silently resetting records',
      () async {
    final database = sqlite3.openInMemory();
    final clock = EvidenceTestClock();
    final repository = SqliteProfileRepository(database, clock: clock.call);
    addTearDown(repository.close);
    await repository
        .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.toddler)]);
    await repository.prepareEvidenceSession('one');
    final original = database
        .select('SELECT payload FROM learning_sessions')
        .single['payload'] as String;
    final corrupted = jsonDecode(original) as Map<String, dynamic>;
    corrupted['schemaVersion'] = 'future';
    database.execute(
        'UPDATE learning_sessions SET payload = ?', [jsonEncode(corrupted)]);
    clock.now = clock.now.add(const Duration(days: 91));
    await expectLater(repository.pruneEvidence(), throwsFormatException);
    expect(database.select('SELECT * FROM learning_sessions'), hasLength(1));
    database.execute('UPDATE learning_sessions SET payload = ?', [original]);
    expect(await repository.pruneEvidence(), 1);
    expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
  });

  test(
      'retention maintenance is bounded and repeated batches preserve the fence',
      () async {
    final database = sqlite3.openInMemory();
    final clock = EvidenceTestClock();
    final repository = SqliteProfileRepository(database, clock: clock.call);
    addTearDown(repository.close);
    await repository
        .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.toddler)]);
    for (var reservation = 0; reservation < 70; reservation++) {
      await repository.prepareEvidenceSession('one');
    }
    final metadata = database
        .select('SELECT payload FROM evidence_meta')
        .single['payload'] as String;
    clock.now = clock.now.add(const Duration(days: 90));
    expect(await repository.pruneEvidence(), 64);
    expect(database.select('SELECT * FROM learning_sessions'), hasLength(6));
    expect(await repository.pruneEvidence(), 6);
    expect(await repository.pruneEvidence(), 0);
    final after = jsonDecode(database
        .select('SELECT payload FROM evidence_meta')
        .single['payload'] as String) as Map;
    final before = jsonDecode(metadata) as Map;
    expect(after['databaseNonce'], before['databaseNonce']);
    expect(after['lastSessionOrdinal'], 70);
    expect((await repository.evidenceSummary('one')).activities, isEmpty);
  });

  test('current evidence schema corruption never creates replacement metadata',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    final original = database
        .select('SELECT payload FROM evidence_meta')
        .single['payload'] as String;
    final corrupted = jsonDecode(original) as Map<String, dynamic>;
    corrupted['schemaVersion'] = 1;
    database.execute(
        'UPDATE evidence_meta SET payload = ?', [jsonEncode(corrupted)]);
    await expectLater(repository.load(), throwsFormatException);
    expect(
        database.select('SELECT payload FROM evidence_meta').single['payload'],
        jsonEncode(corrupted));
    expect(database.select('PRAGMA user_version').single['user_version'], 4);
  });

  test(
      'malformed summary keys reject duplicate rows without choosing or resetting one',
      () async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    await repository
        .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.toddler)]);
    database.execute('DROP TABLE learning_summaries');
    database.execute('''CREATE TABLE learning_summaries (
        profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
        payload TEXT NOT NULL)''');
    final payload =
        jsonEncode(LearnerEvidenceSummary(learnerId: 'one').toJson());
    for (var row = 0; row < 2; row++) {
      database.execute(
          'INSERT INTO learning_summaries VALUES (?, ?)', ['one', payload]);
    }
    await expectLater(repository.evidenceSummary('one'), throwsStateError);
    expect(database.select('SELECT * FROM learning_summaries'), hasLength(2));
  });

  test(
      'two connections serialize reservation and exact outcome replay without lost preferences',
      () async {
    final directory =
        Directory.systemTemp.createTempSync('fidel_evidence_connections_');
    final temporaryRoot = Directory.systemTemp.resolveSymbolicLinksSync();
    final path = p.join(directory.path, 'same.sqlite');
    final clock = EvidenceTestClock();
    final first =
        SqliteProfileRepository(sqlite3.open(path), clock: clock.call);
    final second =
        SqliteProfileRepository(sqlite3.open(path), clock: clock.call);
    addTearDown(() {
      first.close();
      second.close();
      final resolved = directory.resolveSymbolicLinksSync();
      if (p.dirname(resolved) != temporaryRoot ||
          !p.basename(resolved).startsWith('fidel_evidence_connections_')) {
        throw StateError('Refusing cleanup outside owned fixture');
      }
      directory.deleteSync(recursive: true);
    });
    await first
        .replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.preschool)]);
    final tickets = await Future.wait([
      first.prepareEvidenceSession('one'),
      second.prepareEvidenceSession('one')
    ]);
    expect(tickets.map((ticket) => ticket.nextOrdinal).toSet(), hasLength(2));
    final issued = await first.issueEvidenceSession(SessionIssueCommand(
        ticket: tickets.first,
        activity:
            const LearningActivity(LearningActivityKind.personalizedPractice),
        curriculumVersion: 'fidel-core-1',
        plannedItemCount: 1));
    final begun = (await first.applyEvidenceCommand(
            DurableEvidenceCommand.beginPrompt(
                sessionId: issued.session.id,
                expectedRevision: 0,
                promptId: 'one',
                item: evidenceTestGlyph)))
        .next;
    final command = DurableEvidenceCommand.attempt(
        sessionId: begun.session.id,
        expectedRevision: begun.session.revision,
        correct: true,
        occurredAt: clock.now);
    final results = await Future.wait<Object>([
      first.applyEvidenceCommand(command),
      second.patchAppPreferences(const AppPreferencesPatch(
          language: AppLanguage.am, soundEnabled: false)),
      second.applyEvidenceCommand(command),
    ]);
    final outcomes = results.whereType<EvidenceReduction>();
    expect(outcomes.where((result) => result.replayed), hasLength(1));
    expect((await first.loadMastery('one', 'ሀ')).attempts, 1);
    expect(
        (await second.evidenceSummary('one')).activities.values.single.attempts,
        1);
    final journey = await first.loadJourney();
    expect(journey.profiles.single.id, 'one');
    expect(journey.preferences.language, AppLanguage.am);
    expect(journey.preferences.soundEnabled, isFalse);
    await second.replaceAll([]);
    await expectLater(
        first.applyEvidenceCommand(command), throwsA(isA<EvidenceExpired>()));
  });
}
