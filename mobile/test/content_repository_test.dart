import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:fidel_kids/core/content/content_storage_native.dart';
import 'package:fidel_kids/core/content/content_repository.dart';
import 'support/content_repository_contract.dart';
import 'support/content_fixture.dart';

void main() {
  group('Native content transactions', () {
    contentRepositoryContract(
        () async => SqliteContentStorage(sqlite3.openInMemory()));
  });
  test(
      'restart reuses the same content database and never creates learner tables',
      () async {
    final database = sqlite3.openInMemory();
    final store = SqliteContentStorage(database);
    final repository = ContentRepository(store);
    await repository.activate(reviewedContentFixture().encode());
    final reopened = ContentRepository(SqliteContentStorage(database));
    expect((await reopened.load()).active!.version, 1);
    expect(
        database
            .select("SELECT name FROM sqlite_master WHERE type='table'")
            .map((r) => r['name']),
        ['content_state']);
    repository.close();
  });
  test('actual SQLite write failure preserves known-good package', () async {
    final database = sqlite3.openInMemory();
    final repository = ContentRepository(SqliteContentStorage(database));
    await repository.activate(reviewedContentFixture().encode());
    database.execute(
        "CREATE TRIGGER fail_content BEFORE UPDATE ON content_state BEGIN SELECT RAISE(ABORT, 'injected'); END");
    await expectLater(
        repository.activate(reviewedContentFixture(version: 2).encode()),
        throwsA(isA<SqliteException>()));
    expect((await repository.load()).active!.version, 1);
    repository.close();
  });
}
