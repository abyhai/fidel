import 'dart:math';
import 'package:fidel_kids/core/curriculum/fidel_catalog.dart';
import 'package:fidel_kids/core/games/matching_game.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('every core glyph can be targeted for review at each difficulty', () {
    final random = Random(19);
    for (final family in FidelCatalog.families) {
      for (final glyph in family.orders) {
        for (final count in [2, 3, 4]) {
          final question = MatchingQuestion.generate(random,
              choiceCount: count, reviewTarget: glyph);
          expect(question.target, glyph);
          expect(question.choices.toSet().length, count);
          expect(question.choices, contains(glyph));
          expect(question.choices.every(family.orders.contains), isTrue);
        }
      }
    }
  });

  test('saved matching reports remain isolated across children', () async {
    final repo = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repo.close);
    await repo.replaceAll([
      ChildProfile(id: 'a', ageBand: AgeBand.toddler),
      ChildProfile(id: 'b', ageBand: AgeBand.earlyReader),
    ]);
    final now = DateTime.utc(2026);
    for (var i = 0; i < 3; i++) {
      await repo.recordAttempt('a', 'ሙ',
          correctAnswer: true, assisted: false, now: now);
    }
    await repo.recordAttempt('b', 'ሙ',
        correctAnswer: false, assisted: false, now: now);
    final a = await repo.learningReport('a', now);
    final b =
        await repo.learningReport('b', now.add(const Duration(minutes: 10)));
    expect(a.mastered, 1);
    expect(a.accuracy, 1);
    expect(b.mastered, 0);
    expect(b.accuracy, 0);
    expect(b.due, ['ሙ']);
    await repo
        .replaceAll([ChildProfile(id: 'b', ageBand: AgeBand.earlyReader)]);
    await expectLater(repo.learningReport('a', now), throwsFormatException);
    expect((await repo.learningReport('b', now)).attempts, 1);
  });
}
