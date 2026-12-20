import 'dart:async';

import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/games/life_play_rewards.dart';
import 'package:fidel_kids/core/learning/learning_evidence_repository.dart';
import 'package:fidel_kids/core/profiles/learning_archive.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:flutter_test/flutter_test.dart';

typedef ContractTestRegistrar = void
    Function(String description, FutureOr<void> Function() body, {bool? skip});

/// Each contract test receives fresh synthetic storage. The fixture owns the
/// current connection, including any replacement opened by [reopen].
class LearningRepositoryFixture {
  LearningRepositoryFixture({
    required LearningRepository repository,
    required FutureOr<void> Function() cleanup,
    Future<LearningRepository> Function()? reopen,
  })  : _repository = repository,
        _cleanup = cleanup,
        _reopen = reopen;

  LearningRepository? _repository;
  final FutureOr<void> Function() _cleanup;
  final Future<LearningRepository> Function()? _reopen;

  LearningRepository get repository =>
      _repository ?? (throw StateError('The fixture has no open repository.'));

  Future<void> reopen() async {
    final openAgain = _reopen;
    if (openAgain == null) {
      throw StateError('This fixture does not provide reopen semantics.');
    }
    final previous = _repository;
    _repository = null;
    previous?.close();
    _repository = await openAgain();
  }

  Future<void> dispose() async {
    final closing = _repository;
    _repository = null;
    try {
      closing?.close();
    } finally {
      await _cleanup();
    }
  }
}

/// Verifies the existing provisional matching aggregates, without interpreting
/// them as pronunciation/reading proficiency or fabricating session history.
void registerLearningRepositoryContract({
  required String backend,
  required Future<LearningRepositoryFixture> Function() createFixture,
  bool supportsReopen = false,
  ContractTestRegistrar? testRegistrar,
}) {
  final ContractTestRegistrar testCase = testRegistrar ??
      (description, body, {skip}) => test(description, body, skip: skip);
  group('$backend learning repository contract', () {
    LearningRepositoryFixture? fixture;
    final now = DateTime.utc(2026, 1, 1, 12);
    ChildProfile learner(String id, [AgeBand age = AgeBand.preschool]) =>
        ChildProfile(id: id, ageBand: age);

    setUp(() async => fixture = await createFixture());
    tearDown(() async {
      await fixture?.dispose();
      fixture = null;
    });

    testCase('new learners have no fabricated matching evidence', () async {
      final repository = fixture!.repository;
      expect(await repository.load(), isEmpty);
      await repository.replaceAll([learner('one')]);
      final mastery = await repository.loadMastery('one', 'ሀ');
      expect(mastery.attempts, 0);
      expect(mastery.correct, 0);
      expect(mastery.streak, 0);
      expect(mastery.dueAt, isNull);
      expect(mastery.mastered, isFalse);
      final report = await repository.learningReport('one', now);
      expect(report.practiced, 0);
      expect(report.attempts, 0);
      expect(report.mastered, 0);
      expect(report.accuracy, isNull);
      expect(await repository.dueGlyphs('one', now), isEmpty);
    });

    testCase('profiles and saved evidence remain isolated', () async {
      final repository = fixture!.repository;
      await repository.replaceAll([
        learner('one', AgeBand.toddler),
        learner('two', AgeBand.earlyReader),
      ]);
      for (var attempt = 0; attempt < 3; attempt++) {
        await repository.recordAttempt('one', 'ሀ',
            correctAnswer: true, assisted: false, now: now);
      }
      await repository.recordAttempt('two', 'ሀ',
          correctAnswer: false, assisted: false, now: now);
      final one = await repository.learningReport('one', now);
      final two = await repository.learningReport('two', now);
      expect((await repository.load()).map((profile) => profile.id),
          ['one', 'two']);
      expect(one.attempts, 3);
      expect(one.correct, 3);
      expect(one.mastered, 1);
      expect(one.accuracy, 1);
      expect(two.attempts, 1);
      expect(two.correct, 0);
      expect(two.mastered, 0);
      expect(two.accuracy, 0);
      expect((await repository.loadMastery('two', 'ለ')).attempts, 0);
    });

    testCase('reordering and changing age preserve retained evidence',
        () async {
      final repository = fixture!.repository;
      await repository.replaceAll([learner('one'), learner('two')]);
      await repository.recordAttempt('one', 'ሙ',
          correctAnswer: true, assisted: false, now: now);
      await repository.replaceAll([
        learner('two', AgeBand.toddler),
        learner('one', AgeBand.earlyReader),
      ]);
      final profiles = await repository.load();
      expect(profiles.map((profile) => profile.id), ['two', 'one']);
      expect(profiles.map((profile) => profile.ageBand),
          [AgeBand.toddler, AgeBand.earlyReader]);
      expect((await repository.loadMastery('one', 'ሙ')).attempts, 1);
      expect((await repository.learningReport('two', now)).attempts, 0);
    });

    testCase('deletion cascades and a reused id starts without old progress',
        () async {
      var repository = fixture!.repository;
      await repository.replaceAll([learner('one'), learner('two')]);
      await repository.recordAttempt('one', 'ሀ',
          correctAnswer: false, assisted: false, now: now);
      await repository.recordAttempt('two', 'ለ',
          correctAnswer: true, assisted: false, now: now);
      await repository.replaceAll([learner('two')]);
      await expectLater(
          repository.loadMastery('one', 'ሀ'), throwsFormatException);
      await expectLater(
          repository.learningReport('one', now), throwsFormatException);
      if (supportsReopen) {
        await fixture!.reopen();
        repository = fixture!.repository;
      }
      await repository.replaceAll([learner('one'), learner('two')]);
      expect((await repository.loadMastery('one', 'ሀ')).attempts, 0);
      expect((await repository.learningReport('one', now)).practiced, 0);
      expect(
          await repository.dueGlyphs('one', now.add(const Duration(days: 30))),
          isEmpty);
      expect((await repository.loadMastery('two', 'ለ')).attempts, 1);
    });

    testCase(
        'wrong and assisted retries remain evidence without independent streak',
        () async {
      final repository = fixture!.repository;
      await repository.replaceAll([learner('one')]);
      await repository.recordAttempt('one', 'ሀ',
          correctAnswer: true, assisted: false, now: now);
      await repository.recordAttempt('one', 'ሀ',
          correctAnswer: false,
          assisted: false,
          now: now.add(const Duration(minutes: 1)));
      final assistedAt = now.add(const Duration(minutes: 2));
      final assisted = await repository.recordAttempt('one', 'ሀ',
          correctAnswer: true, assisted: true, now: assistedAt);
      expect(assisted.attempts, 3);
      expect(assisted.correct, 2);
      expect(assisted.streak, 0);
      expect(assisted.mastered, isFalse);
      expect(assisted.dueAt, assistedAt.add(const Duration(minutes: 10)));
      final nextAt = now.add(const Duration(minutes: 3));
      final independent = await repository.recordAttempt('one', 'ሀ',
          correctAnswer: true, assisted: false, now: nextAt);
      expect(independent.attempts, 4);
      expect(independent.correct, 3);
      expect(independent.streak, 1);
      expect(independent.mastered, isFalse);
      expect(independent.dueAt, nextAt.add(const Duration(days: 1)));
      final report = await repository.learningReport('one', nextAt);
      expect(report.attempts, 4);
      expect(report.correct, 3);
      expect(report.accuracy, .75);
    });

    testCase('due review uses the boundary and sorts by due time then glyph',
        () async {
      final repository = fixture!.repository;
      await repository.replaceAll([learner('one')]);
      await repository.recordAttempt('one', 'መ',
          correctAnswer: false, assisted: false, now: now);
      await repository.recordAttempt('one', 'ለ',
          correctAnswer: true, assisted: true, now: now);
      await repository.recordAttempt('one', 'ሀ',
          correctAnswer: true, assisted: false, now: now);
      expect(
          await repository.dueGlyphs(
              'one',
              now.add(const Duration(minutes: 10) -
                  const Duration(milliseconds: 1))),
          isEmpty);
      expect(
          await repository.dueGlyphs(
              'one', now.add(const Duration(minutes: 10))),
          ['ለ', 'መ']);
      expect(
          await repository.dueGlyphs('one', now.add(const Duration(days: 1))),
          ['ለ', 'መ', 'ሀ']);
    });

    testCase('invalid replacement collections preserve profiles and progress',
        () async {
      final repository = fixture!.repository;
      await repository.replaceAll([learner('one')]);
      await repository.recordAttempt('one', 'ሀ',
          correctAnswer: true, assisted: false, now: now);
      await expectLater(repository.replaceAll([learner('one'), learner('one')]),
          throwsFormatException);
      await expectLater(
          repository
              .replaceAll(List.generate(9, (index) => learner('extra_$index'))),
          throwsFormatException);
      expect((await repository.load()).map((profile) => profile.id), ['one']);
      expect((await repository.loadMastery('one', 'ሀ')).attempts, 1);
    });

    testCase('invalid targets fail without creating learners or progress',
        () async {
      final repository = fixture!.repository;
      await repository.replaceAll([learner('one')]);
      await expectLater(
          repository.loadMastery('one', 'not-a-glyph'), throwsFormatException);
      await expectLater(
          repository.loadMastery('missing', 'ሀ'), throwsFormatException);
      await expectLater(
          repository.recordAttempt('one', 'not-a-glyph',
              correctAnswer: true, assisted: false, now: now),
          throwsFormatException);
      await expectLater(
          repository.recordAttempt('missing', 'ሀ',
              correctAnswer: true, assisted: false, now: now),
          throwsFormatException);
      await expectLater(
          repository.dueGlyphs('missing', now), throwsFormatException);
      await expectLater(
          repository.learningReport('missing', now), throwsFormatException);
      expect((await repository.load()).map((profile) => profile.id), ['one']);
      expect((await repository.learningReport('one', now)).attempts, 0);
    });

    testCase('concurrent distinct attempts atomically update aggregates',
        () async {
      final repository = fixture!.repository;
      await repository.replaceAll([learner('one')]);
      // These are distinct calls, not duplicate event IDs. Event idempotency is
      // a later session/evidence requirement, not a claim of this aggregate API.
      await Future.wait(List.generate(
          12,
          (index) => repository.recordAttempt('one', 'ሀ',
              correctAnswer: index % 4 != 0,
              assisted: index.isEven,
              now: now)));
      final mastery = await repository.loadMastery('one', 'ሀ');
      expect(mastery.attempts, 12);
      expect(mastery.correct, 9);
      final report = await repository.learningReport('one', now);
      expect(report.attempts, 12);
      expect(report.correct, 9);
    });

    testCase(
        'closing and reopening preserves profile order and aggregate values',
        () async {
      var repository = fixture!.repository;
      await repository.replaceAll([
        learner('two', AgeBand.toddler),
        learner('one', AgeBand.earlyReader),
      ]);
      await repository.recordAttempt('one', 'ሙ',
          correctAnswer: false, assisted: false, now: now);
      await repository.recordAttempt('one', 'ሙ',
          correctAnswer: true, assisted: true, now: now);
      await fixture!.reopen();
      repository = fixture!.repository;
      final profiles = await repository.load();
      expect(profiles.map((profile) => profile.toJson()), [
        {'id': 'two', 'ageBand': 'toddler'},
        {'id': 'one', 'ageBand': 'earlyReader'},
      ]);
      final mastery = await repository.loadMastery('one', 'ሙ');
      expect(mastery.attempts, 2);
      expect(mastery.correct, 1);
      expect(mastery.streak, 0);
      expect(mastery.dueAt, now.add(const Duration(minutes: 10)));
      expect(
          await repository.dueGlyphs(
              'one', now.add(const Duration(minutes: 10))),
          ['ሙ']);
      final report = await repository.learningReport('one', now);
      expect(report.attempts, 2);
      expect(report.correct, 1);
      expect(report.accuracy, .5);
      expect((await repository.learningReport('two', now)).attempts, 0);
    }, skip: !supportsReopen);
  });
}

/// The same durable reward contract runs against real SQLite and IndexedDB.
void registerLifePlayRewardsContract({
  required String backend,
  required Future<LearningRepositoryFixture> Function() createFixture,
}) {
  group('$backend life play rewards', () {
    late LearningRepositoryFixture fixture;
    final one = ChildProfile(id: 'one', ageBand: AgeBand.preschool);
    final two = ChildProfile(id: 'two', ageBand: AgeBand.toddler);
    LifePlayRewardRepository rewards() =>
        fixture.repository as LifePlayRewardRepository;

    setUp(() async {
      fixture = await createFixture();
      await fixture.repository.replaceAll([one, two]);
      await fixture.repository.selectActiveProfile(one.id);
    });
    tearDown(() => fixture.dispose());

    test('atomic unique rewards survive reopen and unlock the next tier',
        () async {
      final start = await rewards().loadLifePlayRewards(one.id);
      expect(start.rewards.stars, 0);
      await expectLater(
          rewards().completeLifePlayMission(start.binding, LifeMissionId.lunch),
          throwsStateError);
      final results = await Future.wait([
        rewards()
            .completeLifePlayMission(start.binding, LifeMissionId.breakfast),
        rewards()
            .completeLifePlayMission(start.binding, LifeMissionId.breakfast),
      ]);
      expect(results.map((r) => r.rewards.stars), [1, 1]);
      await rewards()
          .completeLifePlayMission(start.binding, LifeMissionId.greetings);
      await rewards()
          .completeLifePlayMission(start.binding, LifeMissionId.devices);
      await fixture.reopen();
      final reopened = await rewards().loadLifePlayRewards(one.id);
      expect(reopened.binding, start.binding);
      expect(reopened.rewards.stars, 3);
      expect(reopened.fidelStars, 0);
      final lunch = await rewards()
          .completeLifePlayMission(reopened.binding, LifeMissionId.lunch);
      expect(lunch.rewards.stars, 4);
      final summary = await (fixture.repository as LearningEvidenceRepository)
          .evidenceSummary(one.id);
      expect(summary.activities, isEmpty);
      expect(summary.progress, isEmpty);
      expect(
          (await fixture.repository.learningReport(one.id, DateTime.utc(2026)))
              .attempts,
          0);
      expect(
          await (fixture.repository as LearningArchiveRepository)
              .retainedSessions(one.id),
          isEmpty);
    });

    test('expanded kitchen flags preserve old stars across reopen and backup',
        () async {
      final original = await rewards().loadLifePlayRewards(one.id);
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.breakfast);
      final before = fixture.repository as LearningArchiveRepository;
      final oldBackup =
          LearningArchive.decode((await before.exportArchive()).encode());
      final newResult = await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.yogurtbowl);
      expect(newResult.rewards.stars, 2);
      expect(newResult.rewards.toJson()['version'], '2');
      final backup =
          LearningArchive.decode((await before.exportArchive()).encode());
      await fixture.reopen();
      final reopened = await rewards().loadLifePlayRewards(one.id);
      expect(reopened.rewards.completed,
          {LifeMissionId.breakfast, LifeMissionId.yogurtbowl});
      expect(
          (await rewards().completeLifePlayMission(
                  reopened.binding, LifeMissionId.yogurtbowl))
              .rewards
              .stars,
          2);
      final archive = fixture.repository as LearningArchiveRepository;
      await archive.restoreArchive(oldBackup);
      expect((await rewards().loadLifePlayRewards(one.id)).rewards.completed,
          {LifeMissionId.breakfast});
      await archive.restoreArchive(backup);
      expect((await rewards().loadLifePlayRewards(one.id)).rewards.completed,
          {LifeMissionId.breakfast, LifeMissionId.yogurtbowl});
    });

    test('kindness expansion preserves v2 backups and restores v3 flags',
        () async {
      final original = await rewards().loadLifePlayRewards(one.id);
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.breakfast);
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.yogurtbowl);
      final archive = fixture.repository as LearningArchiveRepository;
      final v2 =
          LearningArchive.decode((await archive.exportArchive()).encode());
      final expanded = await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.feelings);
      expect(expanded.rewards.stars, 3);
      expect(expanded.rewards.toJson()['version'], '3');
      final v3 =
          LearningArchive.decode((await archive.exportArchive()).encode());
      await fixture.reopen();
      final reopened = await rewards().loadLifePlayRewards(one.id);
      expect(reopened.rewards.completed, {
        LifeMissionId.breakfast,
        LifeMissionId.yogurtbowl,
        LifeMissionId.feelings
      });
      expect(
          (await rewards().completeLifePlayMission(
                  reopened.binding, LifeMissionId.feelings))
              .rewards
              .stars,
          3);
      final reopenedArchive = fixture.repository as LearningArchiveRepository;
      await reopenedArchive.restoreArchive(v2);
      final old = await rewards().loadLifePlayRewards(one.id);
      expect(old.rewards.toJson()['version'], '2');
      expect(old.rewards.stars, 2);
      await reopenedArchive.restoreArchive(v3);
      expect((await rewards().loadLifePlayRewards(one.id)).rewards.completed,
          expanded.rewards.completed);
      await fixture.repository.selectActiveProfile(two.id);
      expect((await rewards().loadLifePlayRewards(two.id)).rewards.stars, 0);
      await expectLater(
          rewards().completeLifePlayMission(
              original.binding, LifeMissionId.feelings),
          throwsStateError);
    });

    test('tech expansion preserves v3 backups and restores v4 flags', () async {
      final original = await rewards().loadLifePlayRewards(one.id);
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.breakfast);
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.feelings);
      final archive = fixture.repository as LearningArchiveRepository;
      final v3 =
          LearningArchive.decode((await archive.exportArchive()).encode());
      final expanded = await rewards().completeLifePlayMission(
          original.binding, LifeMissionId.computerbuilder);
      expect(expanded.rewards.stars, 3);
      expect(expanded.rewards.toJson()['version'], '4');
      final v4 =
          LearningArchive.decode((await archive.exportArchive()).encode());
      await fixture.reopen();
      final reopened = await rewards().loadLifePlayRewards(one.id);
      expect(reopened.rewards.completed, {
        LifeMissionId.breakfast,
        LifeMissionId.feelings,
        LifeMissionId.computerbuilder
      });
      expect(
          (await rewards().completeLifePlayMission(
                  reopened.binding, LifeMissionId.computerbuilder))
              .rewards
              .stars,
          3);
      final reopenedArchive = fixture.repository as LearningArchiveRepository;
      await reopenedArchive.restoreArchive(v3);
      final old = await rewards().loadLifePlayRewards(one.id);
      expect(old.rewards.toJson()['version'], '3');
      expect(old.rewards.stars, 2);
      await reopenedArchive.restoreArchive(v4);
      expect((await rewards().loadLifePlayRewards(one.id)).rewards.completed,
          expanded.rewards.completed);
      await fixture.repository.selectActiveProfile(two.id);
      expect((await rewards().loadLifePlayRewards(two.id)).rewards.stars, 0);
      await expectLater(
          rewards().completeLifePlayMission(
              original.binding, LifeMissionId.computerbuilder),
          throwsStateError);
    });

    test('language expansion preserves v4 backups and restores v5 flags',
        () async {
      final original = await rewards().loadLifePlayRewards(one.id);
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.breakfast);
      await rewards().completeLifePlayMission(
          original.binding, LifeMissionId.computerbuilder);
      final archive = fixture.repository as LearningArchiveRepository;
      final v4 =
          LearningArchive.decode((await archive.exportArchive()).encode());
      final expanded = await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.wordhome);
      expect(expanded.rewards.stars, 3);
      expect(expanded.rewards.toJson()['version'], '5');
      final v5 =
          LearningArchive.decode((await archive.exportArchive()).encode());
      await fixture.reopen();
      final reopened = await rewards().loadLifePlayRewards(one.id);
      expect(reopened.rewards.completed, {
        LifeMissionId.breakfast,
        LifeMissionId.computerbuilder,
        LifeMissionId.wordhome
      });
      expect(
          (await rewards().completeLifePlayMission(
                  reopened.binding, LifeMissionId.wordhome))
              .rewards
              .stars,
          3);
      final reopenedArchive = fixture.repository as LearningArchiveRepository;
      await reopenedArchive.restoreArchive(v4);
      final old = await rewards().loadLifePlayRewards(one.id);
      expect(old.rewards.toJson()['version'], '4');
      expect(old.rewards.stars, 2);
      await reopenedArchive.restoreArchive(v5);
      expect((await rewards().loadLifePlayRewards(one.id)).rewards.completed,
          expanded.rewards.completed);
      await fixture.repository.selectActiveProfile(two.id);
      expect((await rewards().loadLifePlayRewards(two.id)).rewards.stars, 0);
      await expectLater(
          rewards().completeLifePlayMission(
              original.binding, LifeMissionId.wordhome),
          throwsStateError);
    });

    test('switch, delete and reused ID cannot inherit a stale binding',
        () async {
      final original = await rewards().loadLifePlayRewards(one.id);
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.breakfast);
      await fixture.repository.selectActiveProfile(two.id);
      await expectLater(
          rewards().completeLifePlayMission(
              original.binding, LifeMissionId.greetings),
          throwsStateError);
      expect((await rewards().loadLifePlayRewards(two.id)).rewards.stars, 0);
      await fixture.repository.selectActiveProfile(one.id);
      expect((await rewards().loadLifePlayRewards(one.id)).rewards.stars, 1);
      await fixture.repository.replaceAll([two]);
      await fixture.repository.replaceAll([one, two]);
      await fixture.repository.selectActiveProfile(one.id);
      final fresh = await rewards().loadLifePlayRewards(one.id);
      expect(fresh.rewards.stars, 0);
      expect(fresh.binding, isNot(original.binding));
      await expectLater(
          rewards().completeLifePlayMission(
              original.binding, LifeMissionId.breakfast),
          throwsStateError);
    });

    test('summary backup restores flags and invalidates old mission binding',
        () async {
      final archive = fixture.repository as LearningArchiveRepository;
      final original = await rewards().loadLifePlayRewards(one.id);
      final legacy =
          LearningArchive.decode((await archive.exportArchive()).encode());
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.breakfast);
      final backup =
          LearningArchive.decode((await archive.exportArchive()).encode());
      await rewards()
          .completeLifePlayMission(original.binding, LifeMissionId.greetings);
      await archive.restoreArchive(backup);
      final restored = await rewards().loadLifePlayRewards(one.id);
      expect(restored.rewards.completed, {LifeMissionId.breakfast});
      expect(restored.binding, isNot(original.binding));
      await expectLater(
          rewards().completeLifePlayMission(
              original.binding, LifeMissionId.greetings),
          throwsStateError);
      await archive.restoreArchive(legacy);
      expect((await rewards().loadLifePlayRewards(one.id)).rewards.stars, 0);
    });
  });
}
