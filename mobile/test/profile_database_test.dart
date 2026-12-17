import 'dart:io';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('profiles survive closing and reopening database', () async {
    final directory = Directory.systemTemp.createTempSync('fidel_test_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final path = '${directory.path}/profiles.sqlite';
    final first = SqliteProfileRepository(sqlite3.open(path));
    await first.replaceAll([
      ChildProfile(id: 'one', ageBand: AgeBand.toddler),
      ChildProfile(id: 'two', ageBand: AgeBand.earlyReader),
    ]);
    first.close();
    final second = SqliteProfileRepository(sqlite3.open(path));
    addTearDown(second.close);
    expect((await second.load()).map((p) => p.id), ['one', 'two']);
  });

  test('transaction rolls back after an insert fails', () async {
    final db = sqlite3.openInMemory();
    final repo = SqliteProfileRepository(db);
    addTearDown(repo.close);
    final original = ChildProfile(id: 'one', ageBand: AgeBand.preschool);
    await repo.replaceAll([original]);
    db.execute(
        "CREATE TRIGGER reject_bad BEFORE INSERT ON profiles WHEN NEW.id = 'bad' BEGIN SELECT RAISE(ABORT, 'test failure'); END");
    await expectLater(
        repo.replaceAll([
          ChildProfile(id: 'two', ageBand: AgeBand.toddler),
          ChildProfile(id: 'bad', ageBand: AgeBand.earlyReader),
        ]),
        throwsA(isA<SqliteException>()));
    expect((await repo.load()).single.id, 'one');
  });

  test('future schema version is rejected', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.dispose);
    db.execute('PRAGMA user_version = 99');
    expect(() => SqliteProfileRepository(db), throwsStateError);
  });
}
