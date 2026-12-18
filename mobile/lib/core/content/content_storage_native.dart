import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'content_repository.dart';
import '../storage/sqlite_safety.dart';

Future<ContentStorage> openContentStorage() async {
  final directory = await getApplicationSupportDirectory();
  final database = sqlite3.open(p.join(directory.path, 'fidel_content.sqlite'));
  try {
    return SqliteContentStorage(database);
  } catch (_) {
    database.dispose();
    rethrow;
  }
}

/// Owns a connection to the content-only database, never the learner database.
final class SqliteContentStorage implements ContentStorage {
  SqliteContentStorage(this.database) {
    configureSqliteSafety(database);
    final version =
        database.select('PRAGMA user_version').single['user_version'];
    if (version != 0 && version != 1) {
      throw StateError('Unsupported content database');
    }
    database.execute('BEGIN IMMEDIATE');
    try {
      database.execute(
          'CREATE TABLE IF NOT EXISTS content_state (id INTEGER PRIMARY KEY CHECK(id=1), payload TEXT NOT NULL)');
      database.execute('PRAGMA user_version=1');
      database.execute('COMMIT');
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }
  final Database database;
  String? _read() => database
      .select('SELECT payload FROM content_state WHERE id=1')
      .firstOrNull?['payload'] as String?;
  @override
  Future<String?> read() async => _read();
  @override
  Future<void> update(String Function(String? current) change) async {
    database.execute('BEGIN IMMEDIATE');
    try {
      final result = change(_read());
      database.execute(
          'INSERT INTO content_state(id,payload) VALUES(1,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload',
          [result]);
      database.execute('COMMIT');
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  void close() => database.dispose();
}
