import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final now = DateTime.utc(2026, 1, 1);
  test('v1 migration preserves existing profiles', () async {
    final db = sqlite3.openInMemory();
    addTearDown(db.dispose);
    db.execute(
        'CREATE TABLE profiles (id TEXT PRIMARY KEY NOT NULL, age_band TEXT NOT NULL, position INTEGER NOT NULL)');
    db.execute("INSERT INTO profiles VALUES ('one', 'toddler', 0)");
    db.execute('PRAGMA user_version = 1');
    final repo = SqliteProfileRepository(db);
    expect((await repo.load()).single.id, 'one');
    expect(db.select('PRAGMA user_version').single['user_version'], 4);
    expect((await repo.loadMastery('one', 'ሀ')).attempts, 0);
  });

  test('progress is isolated, scheduled and preserved on profile update',
      () async {
    final repo = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repo.close);
    final one = ChildProfile(id: 'one', ageBand: AgeBand.toddler);
    final two = ChildProfile(id: 'two', ageBand: AgeBand.preschool);
    await repo.replaceAll([one, two]);
    for (var i = 0; i < 3; i++) {
      await repo.recordAttempt('one', 'ሀ',
          correctAnswer: true, assisted: false, now: now);
    }
    expect((await repo.loadMastery('one', 'ሀ')).mastered, isTrue);
    expect((await repo.loadMastery('two', 'ሀ')).attempts, 0);
    expect(await repo.dueGlyphs('one', now), isEmpty);
    expect(
        await repo.dueGlyphs('one', now.add(const Duration(days: 7))), ['ሀ']);
    await repo.replaceAll([two, one]);
    expect((await repo.loadMastery('one', 'ሀ')).attempts, 3);
    await repo.replaceAll([two]);
    await repo.replaceAll([one, two]);
    expect((await repo.loadMastery('one', 'ሀ')).attempts, 0);
  });

  test('unknown profile or glyph is rejected', () async {
    final repo = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repo.close);
    await repo.replaceAll([ChildProfile(id: 'one', ageBand: AgeBand.toddler)]);
    await expectLater(repo.loadMastery('one', 'x'), throwsFormatException);
    await expectLater(
        repo.recordAttempt('missing', 'ሀ',
            correctAnswer: true, assisted: false, now: now),
        throwsFormatException);
  });
}
