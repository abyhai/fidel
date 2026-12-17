import 'package:sqlite3/sqlite3.dart';
import '../profiles/child_profile.dart';
import '../curriculum/fidel_catalog.dart';
import '../progress/mastery.dart';
import '../progress/learning_report.dart';
import '../profiles/learning_repository.dart';

/// SQLite adapter. Owns its connection; callers must close it.
final class SqliteProfileRepository implements LearningRepository {
  SqliteProfileRepository(this._db) {
    _db.execute('PRAGMA foreign_keys = ON');
    final version = _db.select('PRAGMA user_version').single['user_version'];
    if (version == 0 || version == 1) {
      _transaction(() {
        if (version == 0) {
          _db.execute(
              'CREATE TABLE profiles (id TEXT PRIMARY KEY NOT NULL, age_band TEXT NOT NULL, position INTEGER NOT NULL)');
        }
        _db.execute(
            'CREATE TABLE mastery (profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE, glyph TEXT NOT NULL, attempts INTEGER NOT NULL, correct INTEGER NOT NULL, streak INTEGER NOT NULL, due_ms INTEGER, PRIMARY KEY(profile_id, glyph))');
        _db.execute('PRAGMA user_version = 2');
      });
    } else if (version != 2) {
      throw StateError('Unsupported database schema version');
    }
  }

  final Database _db;

  void _transaction(void Function() action) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      action();
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<List<ChildProfile>> load() async => List.unmodifiable(_db
      .select('SELECT id, age_band FROM profiles ORDER BY position')
      .map((row) => ChildProfile.fromJson(
          {'id': row['id'], 'ageBand': row['age_band']})));

  @override
  Future<void> replaceAll(List<ChildProfile> profiles) async {
    if (profiles.length > 8 ||
        profiles.map((p) => p.id).toSet().length != profiles.length) {
      throw const FormatException('Invalid profile collection');
    }
    _transaction(() {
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
      }
    });
  }

  static final _glyphs = FidelCatalog.families.expand((f) => f.orders).toSet();

  void _validateTarget(String profileId, String glyph) {
    if (!_glyphs.contains(glyph)) throw const FormatException('Unknown glyph');
    if (_db
        .select('SELECT id FROM profiles WHERE id = ?', [profileId]).isEmpty) {
      throw const FormatException('Unknown profile');
    }
  }

  Mastery _decode(Row row) => Mastery(
        attempts: row['attempts'] as int,
        correct: row['correct'] as int,
        streak: row['streak'] as int,
        dueAt: row['due_ms'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(row['due_ms'] as int,
                isUtc: true),
      );

  Mastery _read(String profileId, String glyph) {
    final rows = _db.select(
        'SELECT * FROM mastery WHERE profile_id = ? AND glyph = ?',
        [profileId, glyph]);
    return rows.isEmpty ? const Mastery() : _decode(rows.single);
  }

  @override
  Future<Mastery> loadMastery(String profileId, String glyph) async {
    _validateTarget(profileId, glyph);
    return _read(profileId, glyph);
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
    if (_db
        .select('SELECT id FROM profiles WHERE id = ?', [profileId]).isEmpty) {
      throw const FormatException('Unknown profile');
    }
    return List.unmodifiable(_db.select(
        'SELECT glyph FROM mastery WHERE profile_id = ? AND due_ms <= ? ORDER BY due_ms, glyph',
        [
          profileId,
          now.millisecondsSinceEpoch
        ]).map((row) => row['glyph'] as String));
  }

  @override
  Future<LearningReport> learningReport(String profileId, DateTime now) async {
    if (_db
        .select('SELECT id FROM profiles WHERE id = ?', [profileId]).isEmpty) {
      throw const FormatException('Unknown profile');
    }
    final rows = _db.select(
        'SELECT * FROM mastery WHERE profile_id = ? ORDER BY glyph',
        [profileId]);
    return LearningReport(
        {for (final row in rows) row['glyph'] as String: _decode(row)}, now);
  }

  @override
  void close() => _db.dispose();
}
