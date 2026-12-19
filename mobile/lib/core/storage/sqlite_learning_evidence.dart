import 'dart:convert';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart';

import '../games/life_play.dart';
import '../games/life_play_rewards.dart';
import '../profiles/child_profile.dart';
import '../learning/durable_evidence.dart';
import '../learning/evidence_commit_contract.dart';
import '../learning/learning_evidence.dart';

/// Runs only inside its owning repository's BEGIN IMMEDIATE transaction.
/// The existing SQLite file remains the single atomic commit boundary.
final class SqliteLearningEvidence {
  SqliteLearningEvidence(this.database, this.clock);

  final Database database;
  final DateTime Function() clock;

  static const _tableColumns = {
    'evidence_meta': {'id', 'payload'},
    'learner_incarnations': {'profile_id', 'payload'},
    'learning_sessions': {
      'id',
      'profile_id',
      'expires_at_ms',
      'record_type',
      'payload'
    },
    'learning_summaries': {'profile_id', 'payload'},
  };

  void initialize({required bool migrate}) {
    if (migrate) {
      database.execute('''CREATE TABLE evidence_meta (
        id TEXT PRIMARY KEY NOT NULL CHECK(id = 'evidence'),
        payload TEXT NOT NULL
      )''');
      database.execute('''CREATE TABLE learner_incarnations (
        profile_id TEXT PRIMARY KEY NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
        payload TEXT NOT NULL
      )''');
      database.execute('''CREATE TABLE learning_sessions (
        id TEXT PRIMARY KEY NOT NULL,
        profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
        expires_at_ms INTEGER NOT NULL,
        record_type TEXT NOT NULL CHECK(record_type IN ('reservation', 'session')),
        payload TEXT NOT NULL
      )''');
      database.execute(
          'CREATE INDEX learning_sessions_profile ON learning_sessions(profile_id)');
      database.execute(
          'CREATE INDEX learning_sessions_expiry ON learning_sessions(expires_at_ms)');
      database.execute('''CREATE TABLE learning_summaries (
        profile_id TEXT PRIMARY KEY NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
        payload TEXT NOT NULL
      )''');
      final random = Random.secure();
      final nonce = List.generate(
              16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
          .join();
      _writeMetadata(
          EvidenceMetadata(databaseNonce: nonce, observedNow: clock()));
      ensureLearners();
    }
    _validateSchema();
    while (maintain() != 0) {}
    validateRecords();
  }

  void _validateSchema() {
    for (final entry in _tableColumns.entries) {
      final columns = database.select('PRAGMA table_info(${entry.key})');
      final actual = columns.map((row) => row['name']).toSet();
      if (actual.length != entry.value.length ||
          !actual.containsAll(entry.value)) {
        throw StateError('Unsupported evidence table schema');
      }
      final primaryKey = entry.value.contains('id') ? 'id' : 'profile_id';
      for (final column in columns) {
        if (column['notnull'] != 1 ||
            column['pk'] != (column['name'] == primaryKey ? 1 : 0) ||
            column['type'] !=
                (column['name'] == 'expires_at_ms' ? 'INTEGER' : 'TEXT')) {
          throw StateError('Unsupported evidence column schema');
        }
      }
      if (entry.key == 'evidence_meta') {
        continue;
      }
      final keys = database.select('PRAGMA foreign_key_list(${entry.key})');
      if (keys.length != 1 ||
          keys.single['table'] != 'profiles' ||
          keys.single['from'] != 'profile_id' ||
          keys.single['to'] != 'id' ||
          keys.single['on_delete'] != 'CASCADE') {
        throw StateError('Unsupported evidence relationship schema');
      }
    }
    for (final entry in {
      'learning_sessions_profile': 'profile_id',
      'learning_sessions_expiry': 'expires_at_ms',
    }.entries) {
      final columns = database.select('PRAGMA index_info(${entry.key})');
      if (columns.length != 1 || columns.single['name'] != entry.value) {
        throw StateError('Unsupported evidence index schema');
      }
    }
  }

  static Map<String, Object?> _object(Object? payload) {
    if (payload is! String) {
      throw const FormatException('Invalid evidence payload');
    }
    final value = jsonDecode(payload);
    if (value is! Map || !value.keys.every((key) => key is String)) {
      throw const FormatException('Invalid evidence object');
    }
    return Map<String, Object?>.from(value);
  }

  EvidenceMetadata _metadata() {
    final rows = database.select('SELECT * FROM evidence_meta');
    if (rows.length != 1 || rows.single['id'] != 'evidence') {
      throw const FormatException('Invalid evidence metadata');
    }
    return EvidenceMetadata.fromJson(_object(rows.single['payload']));
  }

  void _writeMetadata(EvidenceMetadata metadata) => database.execute(
      "INSERT INTO evidence_meta VALUES ('evidence', ?) ON CONFLICT(id) DO UPDATE SET payload = excluded.payload",
      [jsonEncode(metadata.toJson())]);

  /// The high-water clock prevents a backwards clock from restoring eligibility.
  int maintain() {
    _validateSchema();
    final metadata = _metadata().observe(clock());
    _validateIncarnations(metadata);
    // Validate before deleting: an unsupported/corrupt record is never reset.
    final expired = database.select(
        'SELECT * FROM learning_sessions WHERE expires_at_ms <= ? ORDER BY expires_at_ms, id LIMIT 64',
        [metadata.observedNowMs]);
    for (final row in expired) {
      if (row['record_type'] == 'reservation') {
        _decodeReservation(row, metadata, live: false);
      } else {
        _decodeSession(row, metadata, live: false);
      }
    }
    _writeMetadata(metadata);
    for (final row
        in database.select('SELECT profile_id FROM learning_summaries')) {
      final current = summary(row['profile_id'] as String);
      final pruned = current.expireDaily(metadata.observedNow);
      if (!identical(current, pruned)) {
        database.execute(
            'UPDATE learning_summaries SET payload = ? WHERE profile_id = ?',
            [jsonEncode(pruned.toJson()), pruned.learnerId]);
      }
    }
    for (final row in expired) {
      database
          .execute('DELETE FROM learning_sessions WHERE id = ?', [row['id']]);
    }
    return expired.length;
  }

  void _learner(String learnerId) {
    if (database
        .select('SELECT id FROM profiles WHERE id = ?', [learnerId]).isEmpty) {
      throw EvidenceLearnerMissing('The learner no longer exists');
    }
  }

  EvidenceLearnerIncarnation _incarnation(String learnerId) {
    _learner(learnerId);
    final rows = database.select(
        'SELECT * FROM learner_incarnations WHERE profile_id = ?', [learnerId]);
    if (rows.length != 1) {
      throw const FormatException('Missing learner incarnation');
    }
    final value =
        EvidenceLearnerIncarnation.fromJson(_object(rows.single['payload']));
    if (value.profileId != learnerId) {
      throw const FormatException('Invalid learner incarnation binding');
    }
    return value;
  }

  void ensureLearners() {
    var metadata = _metadata();
    for (final row
        in database.select('SELECT id FROM profiles ORDER BY position')) {
      final learnerId = row['id'] as String;
      if (database.select(
          'SELECT profile_id FROM learner_incarnations WHERE profile_id = ?',
          [learnerId]).isNotEmpty) {
        continue;
      }
      metadata = metadata.allocateLearner();
      final incarnation = EvidenceLearnerIncarnation(
          profileId: learnerId, generation: metadata.lastLearnerGeneration);
      database.execute('INSERT INTO learner_incarnations VALUES (?, ?)',
          [learnerId, jsonEncode(incarnation.toJson())]);
    }
    _writeMetadata(metadata);
  }

  void validateRecords() {
    final metadata = _metadata();
    _validateIncarnations(metadata);
    final profiles = database
        .select('SELECT id FROM profiles')
        .map((row) => row['id'])
        .toSet();
    for (final row in database.select('SELECT * FROM learning_sessions')) {
      if (row['record_type'] == 'reservation') {
        _decodeReservation(row, metadata);
      } else {
        _decodeSession(row, metadata);
      }
    }
    for (final row in database.select('SELECT * FROM learning_summaries')) {
      final value = LearnerEvidenceSummary.fromJson(_object(row['payload']));
      if (value.learnerId != row['profile_id'] ||
          !profiles.contains(value.learnerId)) {
        throw const FormatException('Invalid summary binding');
      }
    }
  }

  void _validateIncarnations(EvidenceMetadata metadata) {
    final profiles = database
        .select('SELECT id FROM profiles')
        .map((row) => row['id'])
        .toSet();
    final rows = database.select('SELECT * FROM learner_incarnations');
    if (profiles.length != rows.length) {
      throw const FormatException('Invalid incarnation coverage');
    }
    final generations = <int>{};
    for (final row in rows) {
      final value = _incarnation(row['profile_id'] as String);
      if (!profiles.contains(value.profileId) ||
          value.generation > metadata.lastLearnerGeneration ||
          !generations.add(value.generation)) {
        throw const FormatException('Invalid learner generation');
      }
    }
  }

  DurableEvidenceSession _decodeSession(Row row, EvidenceMetadata metadata,
      {bool live = true}) {
    if (row['record_type'] != 'session') {
      throw EvidenceConflict('Session is not activated');
    }
    final value = DurableEvidenceSession.fromJson(_object(row['payload']));
    final ticket = value.issue.ticket;
    if (value.session.id != row['id'] ||
        value.session.learnerId != row['profile_id'] ||
        value.expiresAtMs != row['expires_at_ms'] ||
        value.session.startedAt.isAfter(metadata.observedNow) ||
        ticket.databaseNonce != metadata.databaseNonce ||
        ticket.nextOrdinal > metadata.lastSessionOrdinal ||
        ticket.learnerGeneration !=
            _incarnation(value.session.learnerId).generation) {
      throw const FormatException('Invalid durable session binding');
    }
    if (live) {
      value.requireLive(metadata.observedNow);
    }
    return value;
  }

  EvidenceSessionReservation _decodeReservation(
      Row row, EvidenceMetadata metadata,
      {bool live = true}) {
    if (row['record_type'] != 'reservation') {
      throw const FormatException('Invalid reservation record');
    }
    final value = EvidenceSessionReservation.fromJson(_object(row['payload']));
    final ticket = value.ticket;
    if (value.sessionId != row['id'] ||
        ticket.learnerId != row['profile_id'] ||
        value.expiresAtMs != row['expires_at_ms'] ||
        value.reservedAt.isAfter(metadata.observedNow) ||
        ticket.databaseNonce != metadata.databaseNonce ||
        ticket.nextOrdinal > metadata.lastSessionOrdinal ||
        ticket.learnerGeneration != _incarnation(ticket.learnerId).generation) {
      throw const FormatException('Invalid reservation binding');
    }
    if (live) {
      value.requireLive(metadata.observedNow);
    }
    return value;
  }

  SessionIssueTicket prepare(String learnerId) {
    final metadata = _metadata();
    final generation = _incarnation(learnerId);
    final next = metadata.issueNext();
    final ticket = SessionIssueTicket(
        databaseNonce: metadata.databaseNonce,
        nextOrdinal: next.lastSessionOrdinal,
        learnerId: learnerId,
        learnerGeneration: generation.generation);
    final reservation = EvidenceSessionReservation(
        ticket: ticket, reservedAt: metadata.observedNow);
    database.execute('INSERT INTO learning_sessions VALUES (?, ?, ?, ?, ?)', [
      reservation.sessionId,
      learnerId,
      reservation.expiresAtMs,
      'reservation',
      jsonEncode(reservation.toJson())
    ]);
    _writeMetadata(next);
    return ticket;
  }

  DurableEvidenceSession load(String id) {
    validateLearningEvidenceId(id);
    final rows =
        database.select('SELECT * FROM learning_sessions WHERE id = ?', [id]);
    if (rows.isEmpty) {
      throw EvidenceExpired('The session is expired or unknown');
    }
    return _decodeSession(rows.single, _metadata());
  }

  DurableEvidenceSession issue(SessionIssueCommand command) {
    final metadata = _metadata();
    final ticket = command.ticket;
    if (ticket.databaseNonce != metadata.databaseNonce) {
      throw EvidenceConflict('Database incarnation changed');
    }
    if (ticket.learnerGeneration != _incarnation(ticket.learnerId).generation) {
      throw EvidenceConflict('Learner incarnation changed');
    }
    final rows = database.select(
        'SELECT * FROM learning_sessions WHERE id = ?', [command.sessionId]);
    if (rows.isEmpty) {
      throw EvidenceExpired('Session reservation is expired or unknown');
    }
    final row = rows.single;
    if (row['record_type'] == 'session') {
      final old = _decodeSession(row, metadata);
      if (!old.matchesIssue(command)) {
        throw EvidenceConflict('Session issuance conflicts');
      }
      return old;
    }
    final reservation = _decodeReservation(row, metadata);
    if (!reservation.ticket.matches(ticket)) {
      throw EvidenceConflict('Session reservation conflicts');
    }
    final session = createEvidenceSession(command, reservation.reservedAt);
    _writeSession(session);
    return session;
  }

  void _writeSession(DurableEvidenceSession value) => database.execute(
          'INSERT INTO learning_sessions VALUES (?, ?, ?, ?, ?) ON CONFLICT(id) DO UPDATE SET record_type = excluded.record_type, payload = excluded.payload',
          [
            value.session.id,
            value.session.learnerId,
            value.expiresAtMs,
            'session',
            jsonEncode(value.toJson())
          ]);

  LearnerEvidenceSummary summary(String learnerId) {
    _learner(learnerId);
    final rows = database.select(
        'SELECT payload FROM learning_summaries WHERE profile_id = ?',
        [learnerId]);
    final value = rows.isEmpty
        ? LearnerEvidenceSummary(learnerId: learnerId)
        : LearnerEvidenceSummary.fromJson(_object(rows.single['payload']));
    if (value.learnerId != learnerId) {
      throw const FormatException('Invalid summary binding');
    }
    return value;
  }

  LifePlayRewardBinding _lifePlayBinding(ChildProfile profile) => (
        learnerId: profile.id,
        databaseNonce: _metadata().databaseNonce,
        generation: _incarnation(profile.id).generation,
        ageBand: profile.ageBand,
      );

  LifePlayRewardSnapshot lifePlaySnapshot(ChildProfile profile) =>
      summary(profile.id).lifePlaySnapshot(_lifePlayBinding(profile));

  LifePlayRewardSnapshot completeLifePlayMission(ChildProfile profile,
      LifePlayRewardBinding binding, LifeMissionId missionId) {
    if (_lifePlayBinding(profile) != binding) {
      throw EvidenceConflict('Life play learner incarnation changed');
    }
    final before = summary(profile.id);
    final after = before.recordLifePlayMission(missionId);
    if (!identical(before, after)) {
      database.execute(
          'INSERT INTO learning_summaries VALUES (?, ?) ON CONFLICT(profile_id) DO UPDATE SET payload = excluded.payload',
          [after.learnerId, jsonEncode(after.toJson())]);
    }
    return after.lifePlaySnapshot(binding);
  }

  EvidenceReduction apply(DurableEvidenceCommand command,
      void Function(LearningAttempt, String) project) {
    final current = load(command.sessionId);
    final result = reduceEvidenceCommand(current, command);
    if (result.replayed) {
      return result;
    }
    _writeSession(result.next);
    if (result.attempt != null || result.completion != null) {
      final total = summary(current.session.learnerId)
          .record(result)
          .expireDaily(_metadata().observedNow);
      database.execute(
          'INSERT INTO learning_summaries VALUES (?, ?) ON CONFLICT(profile_id) DO UPDATE SET payload = excluded.payload',
          [total.learnerId, jsonEncode(total.toJson())]);
    }
    final attempt = result.attempt;
    final glyph = result.legacyMasteryGlyph;
    if (attempt != null && glyph != null) {
      project(attempt, glyph);
    }
    return result;
  }
}
