import 'package:sqlite3/sqlite3.dart';
import 'dart:convert';
import '../profiles/learning_archive.dart';
import '../profiles/child_profile.dart';
import '../curriculum/fidel_catalog.dart';
import '../games/life_play.dart';
import '../games/life_play_rewards.dart';
import '../progress/mastery.dart';
import '../progress/learning_report.dart';
import '../profiles/learning_repository.dart';
import '../journey/journey_preferences.dart';
import '../learning/durable_evidence.dart';
import '../learning/evidence_commit_contract.dart';
import '../learning/learning_evidence.dart';
import '../learning/learning_evidence_repository.dart';
import 'sqlite_learning_evidence.dart';
import 'sqlite_safety.dart';

/// SQLite adapter. Owns its connection; callers must close it.
final class SqliteProfileRepository
    implements
        LearningRepository,
        LearningEvidenceRepository,
        LearningArchiveRepository,
        LifePlayRewardRepository {
  SqliteProfileRepository(this._db, {DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc()) {
    configureSqliteSafety(_db);
    _db.execute('PRAGMA foreign_keys = ON');
    // Clears deleted SQLite cells. This cannot erase device backup snapshots.
    _db.execute('PRAGMA secure_delete = ON');
    final version = _db.select('PRAGMA user_version').single['user_version'];
    if (version is! int || version < 0 || version > 4) {
      throw StateError('Unsupported database schema version');
    }
    _transaction(() {
      if (version < 3) {
        if (version == 0) {
          _db.execute(
              'CREATE TABLE profiles (id TEXT PRIMARY KEY NOT NULL, age_band TEXT NOT NULL, position INTEGER NOT NULL)');
        }
        if (version <= 1) {
          _db.execute(
              'CREATE TABLE mastery (profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE, glyph TEXT NOT NULL, attempts INTEGER NOT NULL, correct INTEGER NOT NULL, streak INTEGER NOT NULL, due_ms INTEGER, PRIMARY KEY(profile_id, glyph))');
        }
        final profiles = _readProfiles();
        _validateMasteryRecords(profiles);
        _db.execute('''CREATE TABLE learner_preferences (
          profile_id TEXT PRIMARY KEY NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
          schema_version INTEGER NOT NULL CHECK(schema_version = 1),
          companion TEXT NOT NULL CHECK(companion IN ('buna', 'tera', 'anbessa'))
        )''');
        _db.execute('''CREATE TABLE app_preferences (
          id TEXT PRIMARY KEY NOT NULL CHECK(id = 'app'),
          schema_version INTEGER NOT NULL CHECK(schema_version = 1),
          active_profile_id TEXT REFERENCES profiles(id) ON DELETE SET NULL,
          language TEXT NOT NULL CHECK(language IN ('en', 'am')),
          sound_enabled INTEGER NOT NULL CHECK(sound_enabled IN (0, 1)),
          reduce_motion INTEGER NOT NULL CHECK(reduce_motion IN (0, 1)),
          setup_complete INTEGER NOT NULL CHECK(setup_complete IN (0, 1))
        )''');
        for (final profile in profiles) {
          _db.execute('INSERT INTO learner_preferences VALUES (?, 1, ?)',
              [profile.id, JourneyCompanion.buna.name]);
        }
        _db.execute(
            "INSERT INTO app_preferences VALUES ('app', 1, NULL, 'en', 1, 0, ?)",
            [profiles.isEmpty ? 0 : 1]);
        _db.execute('PRAGMA user_version = 3');
      }
      final snapshot = _readJourney();
      _validateMasteryRecords(snapshot.profiles);
      _evidence = SqliteLearningEvidence(_db, _clock);
      _evidence!.initialize(migrate: version < 4);
      _db.execute('PRAGMA user_version = 4');
    });
  }

  final Database _db;
  final DateTime Function() _clock;
  SqliteLearningEvidence? _evidence;
  bool _closed = false;

  @override
  Future<LearningArchive> exportArchive() async => _transaction(() {
        final journey = _readJourney();
        final mastery = <String, Map<String, Mastery>>{};
        for (final row in _db.select('SELECT * FROM mastery')) {
          mastery.putIfAbsent(row['profile_id'] as String,
              () => {})[row['glyph'] as String] = _decode(row);
        }
        return LearningArchive.create(journey, mastery, {
          for (final p in journey.profiles) p.id: _evidence!.summary(p.id),
        });
      });

  @override
  Future<List<DurableEvidenceSession>> retainedSessions(
          String learnerId) async =>
      _transaction(() {
        _evidence!.summary(
            learnerId); // Validate a live learner, including empty history.
        return List.unmodifiable(_db.select(
            "SELECT id FROM learning_sessions WHERE profile_id=? AND record_type='session'",
            [learnerId]).map((row) => _evidence!.load(row['id'] as String)));
      });

  @override
  Future<void> restoreArchive(LearningArchive archive) async {
    // Revalidate the complete payload before opening the write transaction.
    final backup = LearningArchive.decode(archive.encode());
    _transaction(() {
      _readJourney();
      // FK cascades retire all old sessions and learner generations, even when
      // the imported profile uses the same ID. Metadata counters never rewind.
      _db.execute('DELETE FROM profiles');
      for (var i = 0; i < backup.journey.profiles.length; i++) {
        final p = backup.journey.profiles[i];
        _db.execute(
            'INSERT INTO profiles VALUES (?, ?, ?)', [p.id, p.ageBand.name, i]);
        _db.execute('INSERT INTO learner_preferences VALUES (?, 1, ?)',
            [p.id, backup.journey.learnerPreferences[p.id]!.companion.name]);
        for (final entry in backup.mastery[p.id]!.entries) {
          final m = entry.value;
          _db.execute(
              'INSERT INTO mastery (profile_id,glyph,attempts,correct,streak,due_ms) VALUES (?,?,?,?,?,?)',
              [
                p.id,
                entry.key,
                m.attempts,
                m.correct,
                m.streak,
                m.dueAt!.millisecondsSinceEpoch
              ]);
        }
        _db.execute('INSERT INTO learning_summaries VALUES (?,?)', [
          p.id,
          jsonEncode(
              backup.summaries[p.id]!.expireDaily(_clock().toUtc()).toJson())
        ]);
      }
      final p = backup.journey.preferences;
      _db.execute(
          "UPDATE app_preferences SET active_profile_id=?,language=?,sound_enabled=?,reduce_motion=?,setup_complete=? WHERE id='app'",
          [
            p.activeProfileId,
            p.language.name,
            p.soundEnabled ? 1 : 0,
            p.reduceMotion ? 1 : 0,
            p.setupComplete ? 1 : 0
          ]);
      _evidence!.ensureLearners();
      _evidence!.validateRecords();
      _evidence!.maintain();
      _readJourney();
    });
  }

  T _transaction<T>(T Function() action, {bool maintenance = true}) {
    if (_closed) throw StateError('Learning storage connection is closed');
    if (_evidence != null &&
        _db.select('PRAGMA user_version').single['user_version'] != 4) {
      throw StateError('Unsupported database schema version');
    }
    // Commit expiry even when a later stale/invalid command is rejected.
    if (maintenance && _evidence != null) {
      _transaction(() => _evidence!.maintain(), maintenance: false);
    }
    _db.execute('BEGIN IMMEDIATE');
    try {
      final result = action();
      _db.execute('COMMIT');
      return result;
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<List<ChildProfile>> load() async =>
      _transaction(() => List.unmodifiable(_readProfiles()));

  List<ChildProfile> _readProfiles() {
    final rows = _db.select(
        'SELECT id, age_band, position FROM profiles ORDER BY position');
    if (rows.length > 8) {
      throw const FormatException('Invalid profile collection');
    }
    final profiles = <ChildProfile>[];
    for (var position = 0; position < rows.length; position++) {
      final row = rows[position];
      if (row['position'] is! int || row['position'] != position) {
        throw const FormatException('Invalid profile ordering');
      }
      profiles.add(
          ChildProfile.fromJson({'id': row['id'], 'ageBand': row['age_band']}));
    }
    return profiles;
  }

  @override
  Future<void> replaceAll(List<ChildProfile> profiles) async {
    if (profiles.length > 8 ||
        profiles.map((p) => p.id).toSet().length != profiles.length) {
      throw const FormatException('Invalid profile collection');
    }
    _transaction(() {
      _readJourney();
      final retained = profiles.map((p) => p.id).toSet();
      for (final row in _db.select('SELECT id FROM profiles')) {
        if (!retained.contains(row['id'])) {
          _db.execute('DELETE FROM profiles WHERE id = ?', [row['id']]);
        }
      }
      for (var i = 0; i < profiles.length; i++) {
        final p = profiles[i];
        _db.execute(
            'INSERT INTO profiles (id, age_band, position) VALUES (?, ?, ?) ON CONFLICT(id) DO UPDATE SET age_band = excluded.age_band, position = excluded.position',
            [p.id, p.ageBand.name, i]);
        _db.execute(
            'INSERT INTO learner_preferences (profile_id, schema_version, companion) VALUES (?, 1, ?) ON CONFLICT(profile_id) DO NOTHING',
            [p.id, JourneyCompanion.buna.name]);
      }
      if (profiles.isNotEmpty) {
        _db.execute(
            "UPDATE app_preferences SET setup_complete = 1 WHERE id = 'app'");
      }
      _evidence!.ensureLearners();
    });
  }

  void _validatePreferenceSchema() {
    final version = _db.select('PRAGMA user_version').single['user_version'];
    if (version != 3 && version != 4) {
      throw StateError('Unsupported database schema version');
    }
    const columns = {
      'app_preferences': {
        'id',
        'schema_version',
        'active_profile_id',
        'language',
        'sound_enabled',
        'reduce_motion',
        'setup_complete',
      },
      'learner_preferences': {'profile_id', 'schema_version', 'companion'},
    };
    for (final table in columns.entries) {
      final actual = _db
          .select('PRAGMA table_info(${table.key})')
          .map((row) => row['name'])
          .toSet();
      if (actual.length != table.value.length ||
          !actual.containsAll(table.value)) {
        throw StateError('Unsupported preference table schema');
      }
    }
    for (final entry in {
      'app_preferences': ('active_profile_id', 'SET NULL'),
      'learner_preferences': ('profile_id', 'CASCADE'),
    }.entries) {
      final foreignKeys = _db.select('PRAGMA foreign_key_list(${entry.key})');
      if (foreignKeys.length != 1 ||
          foreignKeys.single['table'] != 'profiles' ||
          foreignKeys.single['from'] != entry.value.$1 ||
          foreignKeys.single['to'] != 'id' ||
          foreignKeys.single['on_delete'] != entry.value.$2) {
        throw StateError('Unsupported preference relationship schema');
      }
    }
  }

  static bool _decodeBoolean(Object? value) {
    if (value is! int || (value != 0 && value != 1)) {
      throw const FormatException('Invalid stored preference boolean');
    }
    return value == 1;
  }

  AppPreferences _readAppPreferences() {
    final rows = _db.select('SELECT * FROM app_preferences');
    if (rows.length != 1 ||
        rows.single['id'] != 'app' ||
        rows.single['schema_version'] != 1) {
      throw const FormatException('Invalid or unsupported app preferences');
    }
    final row = rows.single;
    return AppPreferences.fromJson({
      'activeProfileId': row['active_profile_id'],
      'language': row['language'],
      'soundEnabled': _decodeBoolean(row['sound_enabled']),
      'reduceMotion': _decodeBoolean(row['reduce_motion']),
      'setupComplete': _decodeBoolean(row['setup_complete']),
    });
  }

  JourneySnapshot _readJourney() {
    _validatePreferenceSchema();
    final profiles = _readProfiles();
    var preferences = _readAppPreferences();
    final learners = <String, LearnerPreferences>{};
    for (final row in _db.select('SELECT * FROM learner_preferences')) {
      if (row['schema_version'] != 1) {
        throw const FormatException('Unsupported learner preferences');
      }
      final learner = LearnerPreferences.fromJson({
        'profileId': row['profile_id'],
        'companion': row['companion'],
      });
      if (learners.containsKey(learner.profileId)) {
        throw const FormatException('Duplicate learner preferences');
      }
      learners[learner.profileId] = learner;
    }
    final stale = preferences.activeProfileId != null &&
        !profiles.any((profile) => profile.id == preferences.activeProfileId);
    if (stale) preferences = preferences.withActiveProfile(null);
    final snapshot = JourneySnapshot(
      profiles: profiles,
      preferences: preferences,
      learnerPreferences: learners,
    );
    if (stale) {
      _db.execute(
          "UPDATE app_preferences SET active_profile_id = NULL WHERE id = 'app'");
    }
    return snapshot;
  }

  @override
  Future<JourneySnapshot> loadJourney() async => _transaction(_readJourney);

  @override
  Future<JourneySnapshot> completeSetup(InitialJourneySetup setup) async {
    return _transaction(() {
      final current = _readJourney();
      if (current.preferences.setupComplete || current.profiles.isNotEmpty) {
        throw StateError('Initial setup is already satisfied');
      }
      _db.execute('INSERT INTO profiles VALUES (?, ?, 0)',
          [setup.profile.id, setup.profile.ageBand.name]);
      _db.execute('INSERT INTO learner_preferences VALUES (?, 1, ?)',
          [setup.profile.id, setup.companion.name]);
      _evidence!.ensureLearners();
      _db.execute('''UPDATE app_preferences SET active_profile_id = ?,
          language = ?, sound_enabled = ?, reduce_motion = ?, setup_complete = 1
          WHERE id = 'app' ''', [
        setup.profile.id,
        setup.language.name,
        setup.soundEnabled ? 1 : 0,
        setup.reduceMotion ? 1 : 0,
      ]);
      return _readJourney();
    });
  }

  @override
  Future<AppPreferences> patchAppPreferences(AppPreferencesPatch patch) async {
    return _transaction(() {
      _readJourney();
      if (patch.language != null) {
        _db.execute("UPDATE app_preferences SET language = ? WHERE id = 'app'",
            [patch.language!.name]);
      }
      if (patch.soundEnabled != null) {
        _db.execute(
            "UPDATE app_preferences SET sound_enabled = ? WHERE id = 'app'",
            [patch.soundEnabled! ? 1 : 0]);
      }
      if (patch.reduceMotion != null) {
        _db.execute(
            "UPDATE app_preferences SET reduce_motion = ? WHERE id = 'app'",
            [patch.reduceMotion! ? 1 : 0]);
      }
      return _readAppPreferences();
    });
  }

  @override
  Future<AppPreferences> selectActiveProfile(String? profileId) async {
    if (profileId != null && !isValidJourneyProfileId(profileId)) {
      throw const FormatException('Invalid active profile identifier');
    }
    return _transaction(() {
      final current = _readJourney();
      if (profileId != null &&
          !current.profiles.any((profile) => profile.id == profileId)) {
        throw const FormatException('Unknown profile');
      }
      _db.execute(
          "UPDATE app_preferences SET active_profile_id = ? WHERE id = 'app'",
          [profileId]);
      return current.preferences.withActiveProfile(profileId);
    });
  }

  @override
  Future<LearnerPreferences> setCompanion(
      String profileId, JourneyCompanion companion) async {
    return _transaction(() {
      final current = _readJourney();
      if (!current.learnerPreferences.containsKey(profileId)) {
        throw const FormatException('Unknown profile');
      }
      _db.execute(
          'UPDATE learner_preferences SET companion = ? WHERE profile_id = ?',
          [companion.name, profileId]);
      return LearnerPreferences(profileId: profileId, companion: companion);
    });
  }

  void _validateMasteryRecords(List<ChildProfile> profiles) {
    final ids = profiles.map((profile) => profile.id).toSet();
    for (final row in _db.select('SELECT * FROM mastery')) {
      if (!ids.contains(row['profile_id']) || !_glyphs.contains(row['glyph'])) {
        throw const FormatException('Invalid matching evidence target');
      }
      _decode(row);
    }
  }

  static final _glyphs = FidelCatalog.families.expand((f) => f.orders).toSet();

  void _validateTarget(String profileId, String glyph) {
    if (!_glyphs.contains(glyph)) throw const FormatException('Unknown glyph');
    if (_db
        .select('SELECT id FROM profiles WHERE id = ?', [profileId]).isEmpty) {
      throw const FormatException('Unknown profile');
    }
  }

  static void _validateMasteryValues(
      Object? attempts, Object? correct, Object? streak, Object? due) {
    if (attempts is! int ||
        attempts < 0 ||
        correct is! int ||
        correct < 0 ||
        correct > attempts ||
        streak is! int ||
        streak < 0 ||
        streak > correct ||
        (due != null &&
            (due is! int ||
                due < -8640000000000000 ||
                due > 8640000000000000))) {
      throw const FormatException('Invalid stored matching evidence');
    }
  }

  Mastery _decode(Row row) {
    _validateMasteryValues(
        row['attempts'], row['correct'], row['streak'], row['due_ms']);
    return Mastery(
      attempts: row['attempts'] as int,
      correct: row['correct'] as int,
      streak: row['streak'] as int,
      dueAt: row['due_ms'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row['due_ms'] as int,
              isUtc: true),
    );
  }

  Mastery _read(String profileId, String glyph) {
    final rows = _db.select(
        'SELECT * FROM mastery WHERE profile_id = ? AND glyph = ?',
        [profileId, glyph]);
    return rows.isEmpty ? const Mastery() : _decode(rows.single);
  }

  @override
  Future<Mastery> loadMastery(String profileId, String glyph) async {
    return _transaction(() {
      _validateTarget(profileId, glyph);
      return _read(profileId, glyph);
    });
  }

  @override
  Future<Mastery> recordAttempt(
    String profileId,
    String glyph, {
    required bool correctAnswer,
    required bool assisted,
    required DateTime now,
  }) async {
    late Mastery next;
    _transaction(() {
      _validateTarget(profileId, glyph);
      next = _read(profileId, glyph)
          .record(correctAnswer: correctAnswer, assisted: assisted, now: now);
      _validateMasteryValues(next.attempts, next.correct, next.streak,
          next.dueAt?.millisecondsSinceEpoch);
      _db.execute(
          'INSERT INTO mastery (profile_id, glyph, attempts, correct, streak, due_ms) VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT(profile_id, glyph) DO UPDATE SET attempts = excluded.attempts, correct = excluded.correct, streak = excluded.streak, due_ms = excluded.due_ms',
          [
            profileId,
            glyph,
            next.attempts,
            next.correct,
            next.streak,
            next.dueAt?.millisecondsSinceEpoch
          ]);
    });
    return next;
  }

  @override
  Future<List<String>> dueGlyphs(String profileId, DateTime now) async {
    return _transaction(() {
      if (_db.select(
          'SELECT id FROM profiles WHERE id = ?', [profileId]).isEmpty) {
        throw const FormatException('Unknown profile');
      }
      return List.unmodifiable(_db.select(
          'SELECT glyph FROM mastery WHERE profile_id = ? AND due_ms <= ? ORDER BY due_ms, glyph',
          [
            profileId,
            now.millisecondsSinceEpoch
          ]).map((row) => row['glyph'] as String));
    });
  }

  @override
  Future<LearningReport> learningReport(String profileId, DateTime now) async {
    return _transaction(() {
      if (_db.select(
          'SELECT id FROM profiles WHERE id = ?', [profileId]).isEmpty) {
        throw const FormatException('Unknown profile');
      }
      final rows = _db.select(
          'SELECT * FROM mastery WHERE profile_id = ? ORDER BY glyph',
          [profileId]);
      return LearningReport(
          {for (final row in rows) row['glyph'] as String: _decode(row)}, now);
    });
  }

  @override
  Future<SessionIssueTicket> prepareEvidenceSession(String learnerId) async =>
      _transaction(() => _evidence!.prepare(learnerId));

  @override
  Future<DurableEvidenceSession> issueEvidenceSession(
          SessionIssueCommand command) async =>
      _transaction(() => _evidence!.issue(command));

  @override
  Future<DurableEvidenceSession> loadEvidenceSession(String sessionId) async =>
      _transaction(() => _evidence!.load(sessionId));

  @override
  Future<EvidenceReduction> applyEvidenceCommand(
          DurableEvidenceCommand command) async =>
      _transaction(() => _evidence!.apply(command, _projectEvidenceAttempt));

  void _projectEvidenceAttempt(LearningAttempt attempt, String glyph) {
    _validateTarget(attempt.learnerId, glyph);
    final next = _read(attempt.learnerId, glyph).record(
        correctAnswer: attempt.result.correct,
        assisted: attempt.result.assistance != AssistanceLevel.none,
        now: attempt.occurredAt);
    _validateMasteryValues(next.attempts, next.correct, next.streak,
        next.dueAt?.millisecondsSinceEpoch);
    _db.execute(
        '''INSERT INTO mastery VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(profile_id, glyph) DO UPDATE SET attempts = excluded.attempts,
        correct = excluded.correct, streak = excluded.streak, due_ms = excluded.due_ms''',
        [
          attempt.learnerId,
          glyph,
          next.attempts,
          next.correct,
          next.streak,
          next.dueAt?.millisecondsSinceEpoch,
        ]);
  }

  ChildProfile _activeLifePlayProfile(String learnerId) {
    final profile = _readJourney().activeProfile;
    if (profile == null || profile.id != learnerId) {
      throw EvidenceConflict('Life play learner is no longer active');
    }
    return profile;
  }

  @override
  Future<LifePlayRewardSnapshot> loadLifePlayRewards(String learnerId) async =>
      _transaction(
          () => _evidence!.lifePlaySnapshot(_activeLifePlayProfile(learnerId)));

  @override
  Future<LifePlayRewardSnapshot> completeLifePlayMission(
          LifePlayRewardBinding binding, LifeMissionId missionId) async =>
      _transaction(() => _evidence!.completeLifePlayMission(
          _activeLifePlayProfile(binding.learnerId), binding, missionId));

  @override
  Future<LearnerEvidenceSummary> evidenceSummary(String learnerId) async =>
      _transaction(() => _evidence!.summary(learnerId));

  @override
  Future<int> pruneEvidence() async =>
      _transaction(() => _evidence!.maintain(), maintenance: false);

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _db.dispose();
  }
}
