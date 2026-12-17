@TestOn('vm')
library;

import 'dart:async';

import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/evidence_game_driver.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/fault_learning_repository.dart';

const _activity = LearningActivity(LearningActivityKind.personalizedPractice);

/// Faults wrap the actual SQL transaction; a lost reply never invents a write.
class _LifecyclePort extends FaultLearningRepository {
  _LifecyclePort(super.delegate);
  DurableEvidenceCommandKind? failKind, loseKind;
  final observed = <DurableEvidenceCommand>[];
  int prepares = 0;

  @override
  Future<SessionIssueTicket> prepareEvidenceSession(String learnerId) {
    prepares++;
    return super.prepareEvidenceSession(learnerId);
  }

  @override
  Future<EvidenceReduction> applyEvidenceCommand(
      DurableEvidenceCommand command) async {
    observed.add(command);
    if (command.kind == failKind) {
      throw StateError('Synthetic lifecycle failure before commit');
    }
    final result = await super.applyEvidenceCommand(command);
    if (command.kind == loseKind) {
      throw StateError('Synthetic lifecycle acknowledgement lost after commit');
    }
    return result;
  }
}

Future<bool> _transition(EvidenceGameDriver driver,
        DurableEvidenceCommandKind kind, VoidCallback onCommitted) =>
    switch (kind) {
      DurableEvidenceCommandKind.pause =>
        driver.pause(onCommitted: onCommitted),
      DurableEvidenceCommandKind.interrupt =>
        driver.interrupt(onCommitted: onCommitted),
      DurableEvidenceCommandKind.resume =>
        driver.resume(onCommitted: onCommitted),
      DurableEvidenceCommandKind.abandon =>
        driver.abandon(onCommitted: onCommitted),
      _ => throw ArgumentError.value(kind),
    };

void main() {
  late DateTime now;
  late Database database;
  late SqliteProfileRepository repository;
  late _LifecyclePort port;
  late ValueNotifier<bool> availability;
  late EvidenceGameDriver driver;
  var refreshes = 0;
  var disposed = false;

  Future<void> start({int count = 2}) async {
    expect(
        await driver.start(
            learnerId: 'a', activity: _activity, plannedItemCount: count),
        isTrue);
  }

  setUp(() async {
    now = DateTime.utc(2026, 1, 1);
    refreshes = 0;
    disposed = false;
    database = sqlite3.openInMemory();
    repository = SqliteProfileRepository(database, clock: () => now);
    port = _LifecyclePort(repository);
    availability = ValueNotifier(false);
    driver = EvidenceGameDriver(
      load: () async => port,
      canMutate: () => !availability.value,
      reopen: () => !availability.value,
      clock: () => now,
      beginWrite: () {
        availability.value = true;
        return () => availability.value = false;
      },
      onPracticeCommit: () => refreshes++,
      availability: availability,
    );
    await repository.replaceAll([
      ChildProfile(id: 'a', ageBand: AgeBand.preschool),
      ChildProfile(id: 'b', ageBand: AgeBand.toddler),
    ]);
  });

  tearDown(() {
    if (!disposed) driver.dispose();
    availability.dispose();
    repository.close();
  });

  for (final kind in [
    DurableEvidenceCommandKind.pause,
    DurableEvidenceCommandKind.interrupt,
    DurableEvidenceCommandKind.resume,
    DurableEvidenceCommandKind.abandon,
  ]) {
    test('lost $kind reply reconciles and replays the exact pending command',
        () async {
      await start();
      if (kind == DurableEvidenceCommandKind.resume) {
        expect(await driver.pause(), isTrue);
      }
      final before = driver.session!;
      var callbacks = 0;
      port.loseKind = kind;
      expect(await _transition(driver, kind, () => callbacks++), isFalse);
      final frozen = port.observed.last;
      expect(callbacks, 0);
      expect(driver.hasPending, isTrue);
      expect(driver.session!.session.revision, before.session.revision);
      final persisted = await repository.loadEvidenceSession(before.session.id);
      expect(persisted.session.revision, before.session.revision + 1);
      await driver.reconcile();
      expect(driver.session!.session.status, persisted.session.status);
      final calls = port.observed.length;
      expect(
          await driver.answer(
              promptId: 'one', target: 'ሀ', correct: true, onCommitted: () {}),
          isFalse);
      expect(
          await driver.hint(promptId: 'one', target: 'ሀ', onCommitted: () {}),
          isFalse);
      expect(port.observed, hasLength(calls));
      port.loseKind = null;
      expect(await driver.retry(), isTrue);
      expect(identical(port.observed.last, frozen), isTrue);
      expect(callbacks, 1);
      expect(driver.session!.session.revision, persisted.session.revision);
      expect(driver.session!.session.startedAt, before.session.startedAt);
      expect(driver.session!.expiresAt, before.expiresAt);
      expect(driver.session!.attempts, isEmpty);
      expect(driver.session!.completion, isNull);
      expect(driver.complete, isFalse);
      expect((await repository.evidenceSummary('a')).activities, isEmpty);
      expect((await repository.loadMastery('a', 'ሀ')).attempts, 0);
      expect(refreshes, 0);
      final acknowledgedCalls = port.observed.length;
      expect(await driver.retry(), isFalse);
      expect(await _transition(driver, kind, () => callbacks++), isFalse);
      expect(port.observed, hasLength(acknowledgedCalls));
      expect(callbacks, 1);
    });
  }

  test(
      'pending answer blocks lifecycle replacement and keeps wrong/hint support',
      () async {
    await start();
    final expiresAt = driver.session!.expiresAt;
    port.failAttempt = true;
    expect(
        await driver.answer(
            promptId: 'one', target: 'ሀ', correct: false, onCommitted: () {}),
        isFalse);
    final answer = port.observed.last;
    final calls = port.observed.length;
    expect(await driver.pause(), isFalse);
    expect(await driver.interrupt(), isFalse);
    expect(await driver.resume(), isFalse);
    expect(await driver.abandon(), isFalse);
    expect(port.observed, hasLength(calls));
    port.failAttempt = false;
    expect(await driver.retry(), isTrue);
    expect(identical(port.observed.last, answer), isTrue);
    expect(await driver.hint(promptId: 'one', target: 'ሀ', onCommitted: () {}),
        isTrue);
    expect(await driver.pause(), isTrue);
    final pausedCalls = port.observed.length;
    expect(
        await driver.answer(
            promptId: 'one', target: 'ሀ', correct: true, onCommitted: () {}),
        isFalse);
    expect(await driver.hint(promptId: 'one', target: 'ሀ', onCommitted: () {}),
        isFalse);
    expect(await driver.pause(), isFalse);
    expect(port.observed, hasLength(pausedCalls));
    expect(await driver.interrupt(), isTrue);
    expect(await driver.interrupt(), isFalse);
    expect(await driver.resume(), isTrue);
    expect(
        await driver.answer(
            promptId: 'one', target: 'ሀ', correct: true, onCommitted: () {}),
        isTrue);
    final saved = driver.session!;
    expect(saved.attempts, hasLength(2));
    expect(saved.attempts.last.result.assistance, AssistanceLevel.hintAndRetry);
    expect(saved.expiresAt, expiresAt);
    expect(saved.completion, isNull);
    expect(refreshes, 2);
    final summary =
        (await repository.evidenceSummary('a')).activities[_activity.kind]!;
    expect(summary.attempts, 2);
    expect(summary.independentCorrect, 0);
    expect(summary.assistedCorrect, 1);
    expect(summary.completedSessions, 0);
    expect((await repository.loadMastery('a', 'ሀ')).streak, 0);
  });

  test('a delayed pause holds the same queue and rejects concurrent actions',
      () async {
    await start();
    port.barrierKind = DurableEvidenceCommandKind.pause;
    port.commandEntered = Completer<void>();
    port.commandBarrier = Completer<void>();
    final saving = driver.pause();
    await port.commandEntered!.future;
    expect(driver.busy, isTrue);
    expect(await driver.pause(), isFalse);
    expect(await driver.interrupt(), isFalse);
    expect(await driver.abandon(), isFalse);
    expect(
        await driver.answer(
            promptId: 'one', target: 'ሀ', correct: true, onCommitted: () {}),
        isFalse);
    expect(port.observed, hasLength(1));
    port.commandBarrier!.complete();
    expect(await saving, isTrue);
    expect(driver.session!.session.status, LearningSessionStatus.paused);
    expect(driver.busy, isFalse);
    expect(availability.value, isFalse);
  });

  test('global storage ownership prevents an explicit transition before I/O',
      () async {
    await start();
    availability.value = true;
    expect(await driver.pause(), isFalse);
    expect(await driver.interrupt(), isFalse);
    expect(await driver.abandon(), isFalse);
    expect(driver.hasPending, isFalse);
    expect(port.observed, isEmpty);
    availability.value = false;
    expect(await driver.pause(), isTrue);
  });

  test(
      'a competing lifecycle slot rejects retry without rewinding the snapshot',
      () async {
    await start();
    port.failKind = DurableEvidenceCommandKind.pause;
    var callbacks = 0;
    expect(await driver.pause(onCommitted: () => callbacks++), isFalse);
    final frozen = port.observed.single;
    await repository.applyEvidenceCommand(DurableEvidenceCommand.interrupt(
        sessionId: frozen.sessionId,
        expectedRevision: frozen.expectedRevision));
    await driver.reconcile();
    port.failKind = null;
    expect(await driver.retry(), isFalse);
    expect(identical(port.observed.last, frozen), isTrue);
    expect(driver.session!.session.status, LearningSessionStatus.interrupted);
    expect(driver.session!.session.revision, 1);
    expect(driver.requiresNewRound, isTrue);
    expect(driver.hasPending, isFalse);
    expect(callbacks, 0);
    expect((await repository.evidenceSummary('a')).activities, isEmpty);
  });

  test('expired pending lifecycle details are cleared without issuing a round',
      () async {
    await start();
    port.loseKind = DurableEvidenceCommandKind.pause;
    expect(await driver.pause(), isFalse);
    now = now.add(evidenceDetailRetention);
    expect(driver.checkExpiry(), isTrue);
    await driver.reconcile();
    await Future<void>.delayed(Duration.zero);
    expect(driver.session, isNull);
    expect(driver.hasPending, isFalse);
    expect(driver.requiresNewRound, isTrue);
    expect(await driver.retry(), isFalse);
    expect(await driver.resume(), isFalse);
    expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
    expect(port.prepares, 1);
    expect((await repository.evidenceSummary('a')).activities, isEmpty);
  });

  test(
      'a deleted and re-added learner cannot receive a queued lifecycle action',
      () async {
    await start();
    port.failKind = DurableEvidenceCommandKind.pause;
    var callbacks = 0;
    expect(await driver.pause(onCommitted: () => callbacks++), isFalse);
    await repository.replaceAll([
      ChildProfile(id: 'b', ageBand: AgeBand.toddler),
    ]);
    await repository.replaceAll([
      ChildProfile(id: 'a', ageBand: AgeBand.preschool),
      ChildProfile(id: 'b', ageBand: AgeBand.toddler),
    ]);
    port.failKind = null;
    expect(await driver.retry(), isFalse);
    // Expired/missing detail schedules the existing maintenance transaction.
    // Its release uses the app-scoped gate, which must outlive that transaction.
    await Future<void>.delayed(Duration.zero);
    expect(driver.requiresNewRound, isTrue);
    expect(driver.session, isNull);
    expect(driver.hasPending, isFalse);
    expect(callbacks, 0);
    expect(port.prepares, 1);
    expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
    expect((await repository.evidenceSummary('a')).activities, isEmpty);
  });

  test('terminal completion cannot pause, resume, interrupt or abandon',
      () async {
    await start(count: 1);
    expect(
        await driver.answer(
            promptId: 'one', target: 'ሀ', correct: true, onCommitted: () {}),
        isTrue);
    expect(driver.complete, isTrue);
    final calls = port.observed.length;
    expect(await driver.pause(), isFalse);
    expect(await driver.resume(), isFalse);
    expect(await driver.interrupt(), isFalse);
    expect(await driver.abandon(), isFalse);
    expect(port.observed, hasLength(calls));
    expect(driver.session!.completion!.completedItemCount, 1);
    expect(
        (await repository.evidenceSummary('a'))
            .activities[_activity.kind]!
            .completedSessions,
        1);
  });

  test(
      'lifecycle notifications and disposal never write an automatic transition',
      () async {
    await start();
    final id = driver.session!.session.id;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.detached,
    ]) {
      driver.didChangeAppLifecycleState(state);
    }
    expect(port.observed, isEmpty);
    expect(await driver.pause(), isTrue);
    final calls = port.observed.length;
    driver.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(Duration.zero);
    expect(driver.session!.session.status, LearningSessionStatus.paused);
    expect(port.observed, hasLength(calls));
    driver.dispose();
    disposed = true;
    expect((await repository.loadEvidenceSession(id)).session.status,
        LearningSessionStatus.paused);
    expect(port.observed, hasLength(calls));
  });
}
