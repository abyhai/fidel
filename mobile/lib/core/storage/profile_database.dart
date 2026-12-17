import 'package:sqlite3/sqlite3.dart';
import '../profiles/child_profile.dart';
import '../profiles/profile_repository.dart';

/// SQLite adapter. Owns its connection; callers must close it.
final class SqliteProfileRepository implements ProfileRepository {
  SqliteProfileRepository(this._db) {
    _db.execute('PRAGMA foreign_keys = ON');
    final version = _db.select('PRAGMA user_version').single['user_version'];
    if (version == 0) {
      _transaction(() {
        _db.execute('CREATE TABLE profiles (id TEXT PRIMARY KEY NOT NULL, age_band TEXT NOT NULL, position INTEGER NOT NULL)');
        _db.execute('PRAGMA user_version = 1');
      });
    } else if (version != 1) {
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
  Future<List<ChildProfile>> load() async => List.unmodifiable(
    _db.select('SELECT id, age_band FROM profiles ORDER BY position').map(
      (row) => ChildProfile.fromJson({'id': row['id'], 'ageBand': row['age_band']})));

  @override
  Future<void> replaceAll(List<ChildProfile> profiles) async {
    if (profiles.length > 8 ||
        profiles.map((p) => p.id).toSet().length != profiles.length) {
      throw const FormatException('Invalid profile collection');
    }
    _transaction(() {
      _db.execute('DELETE FROM profiles');
      for (var i = 0; i < profiles.length; i++) {
        final p = profiles[i];
        _db.execute('INSERT INTO profiles (id, age_band, position) VALUES (?, ?, ?)',
          [p.id, p.ageBand.name, i]);
      }
    });
  }

  void close() => _db.dispose();
}
