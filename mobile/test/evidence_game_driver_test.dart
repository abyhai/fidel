import 'dart:async';

import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/evidence_game_driver.dart';
import 'package:fidel_kids/core/learning/evidence_providers.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/game_evidence_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/fault_learning_repository.dart';

const _activity = LearningActivity(LearningActivityKind.personalizedPractice);

class _Port extends FaultLearningRepository {
  _Port(super.delegate);
  int prepares = 0, issues = 0, loads = 0, prunes = 0;
  bool losePrepareReply = false, loseIssueReply = false;
  Completer<void>? prepareEntered, prepareBarrier;
  final issueCommands = <SessionIssueCommand>[];
  @override
  Future<SessionIssueTicket> prepareEvidenceSession(String id) async {
    prepares++;
    final ticket = await super.prepareEvidenceSession(id);
    if (prepareEntered?.isCompleted == false) prepareEntered!.complete();
    if (prepareBarrier != null) await prepareBarrier!.future;
    if (losePrepareReply) throw StateError('Lost reservation reply');
    return ticket;
  }

  @override
  Future<DurableEvidenceSession> issueEvidenceSession(
      SessionIssueCommand command) async {
    issues++;
    issueCommands.add(command);
    final result = await super.issueEvidenceSession(command);
    if (loseIssueReply) throw StateError('Lost issue reply');
    return result;
  }

  @override
  Future<DurableEvidenceSession> loadEvidenceSession(String id) {
    loads++;
    return super.loadEvidenceSession(id);
  }

  @override
  Future<int> pruneEvidence() {
    prunes++;
    return super.pruneEvidence();
  }
}

class _NoEvidence extends Fake implements LearningRepository {
  @override
  void close() {}
}

void main() {
  late DateTime now;
  late Database database;
  late SqliteProfileRepository repository;
  late _Port port;
  late ValueNotifier<bool> availability;
  late List<EvidenceGameDriver> drivers;
  var refreshes = 0;
  var reopens = 0;

  EvidenceGameDriver driver({WidgetsBinding? binding}) {
    final result = EvidenceGameDriver(
      load: () async => port,
      canMutate: () => !availability.value,
      reopen: () {
        reopens++;
        return !availability.value;
      },
      clock: () => now,
      beginWrite: () {
        availability.value = true;
        return () => availability.value = false;
      },
      onPracticeCommit: () => refreshes++,
      availability: availability,
      binding: binding,
    );
    drivers.add(result);
    return result;
  }

  Future<void> start(EvidenceGameDriver round, {int count = 2}) async {
    expect(
        await round.start(
            learnerId: 'a', activity: _activity, plannedItemCount: count),
        isTrue);
  }

  setUp(() async {
    now = DateTime.utc(2026, 1, 1);
    refreshes = 0;
    reopens = 0;
    availability = ValueNotifier(false);
    drivers = [];
    database = sqlite3.openInMemory();
    repository = SqliteProfileRepository(database, clock: () => now);
    port = _Port(repository);
    await repository.replaceAll([
      ChildProfile(id: 'a', ageBand: AgeBand.preschool),
      ChildProfile(id: 'b', ageBand: AgeBand.toddler),
    ]);
  });
  tearDown(() {
    for (final round in drivers) {
      round.dispose();
    }
    availability.dispose();
    repository.close();
  });

  test(
      'constructing/browsing never prepares and concurrent starts reserve once',
      () async {
    final round = driver();
    expect(port.prepares, 0);
    port.prepareEntered = Completer<void>();
    port.prepareBarrier = Completer<void>();
    final pending =
        round.start(learnerId: 'a', activity: _activity, plannedItemCount: 2);
    await port.prepareEntered!.future;
    expect(
        await round.start(
            learnerId: 'b', activity: _activity, plannedItemCount: 1),
        isFalse);
    expect(port.prepares, 1);
    port.prepareBarrier!.complete();
    expect(await pending, isTrue);
    expect(round.learnerId, 'a');
  });

  test('failed wrong answer blocks alternatives and retries the exact command',
      () async {
    final round = driver();
    await start(round);
    port.failAttempt = true;
    var advances = 0;
    expect(
        await round.answer(
            promptId: 'one',
            target: 'ሀ',
            correct: false,
            onCommitted: () => advances++),
        isFalse);
    expect(advances, 0);
    expect(round.hasPending, isTrue);
    final original = port.attemptedCommands.single;
    expect(await round.hint(promptId: 'one', target: 'ሀ', onCommitted: () {}),
        isFalse);
    port.failAttempt = false;
    expect(await round.retry(), isTrue);
    expect(identical(port.attemptedCommands.last, original), isTrue);
    expect(advances, 1);
    expect(
        await round.answer(
            promptId: 'one',
            target: 'ሀ',
            correct: true,
            onCommitted: () => advances++),
        isTrue);
    expect(round.session!.attempts, hasLength(2));
    expect(
        round.session!.attempts.last.result.assistance, AssistanceLevel.retry);
    expect((await repository.loadMastery('a', 'ሀ')).streak, 0);
  });

  test('lost answer reply refreshes display once and never inflates progress',
      () async {
    final round = driver();
    await start(round);
    port.loseAttemptReply = true;
    var advances = 0;
    expect(
        await round.answer(
            promptId: 'one',
            target: 'ሀ',
            correct: true,
            onCommitted: () => advances++),
        isFalse);
    expect((await repository.loadMastery('a', 'ሀ')).attempts, 1);
    expect(advances, 0);
    port.loseAttemptReply = false;
    expect(await round.retry(), isTrue);
    expect(advances, 1);
    expect(refreshes, 1);
    expect(await round.retry(), isFalse);
    expect((await repository.loadMastery('a', 'ሀ')).attempts, 1);
    expect(reopens, 1);
  });

  test('final UI completion waits for exact finish acknowledgement', () async {
    final round = driver();
    await start(round, count: 1);
    port.loseFinishReply = true;
    var advances = 0;
    expect(
        await round.answer(
            promptId: 'one',
            target: 'ሀ',
            correct: true,
            onCommitted: () => advances++),
        isFalse);
    expect(advances, 0);
    expect(
        (await repository.evidenceSummary('a'))
            .activities[_activity.kind]!
            .completedSessions,
        1);
    final finish = port.commands.last;
    port.loseFinishReply = false;
    expect(await round.retry(), isTrue);
    expect(identical(port.commands.last, finish), isTrue);
    expect(advances, 1);
    expect(round.complete, isTrue);
    expect(port.attemptedCommands, hasLength(1));
  });

  for (final ownReceipt in [true, false]) {
    test(
        'reconciled terminal state checks the frozen finish receipt: $ownReceipt',
        () async {
      final round = driver();
      await start(round, count: 1);
      port.failFinish = true;
      var advances = 0;
      expect(
          await round.answer(
              promptId: 'one',
              target: 'ሀ',
              correct: true,
              onCommitted: () => advances++),
          isFalse);
      final frozen = port.commands.last;
      port.failFinish = false;
      final terminal = await repository.applyEvidenceCommand(ownReceipt
          ? frozen
          : DurableEvidenceCommand.finish(
              sessionId: frozen.sessionId,
              expectedRevision: frozen.expectedRevision,
              completedAt: now.add(const Duration(milliseconds: 1))));
      await round.reconcile();
      expect(round.session!.session.revision, terminal.next.session.revision);
      expect(await round.retry(), ownReceipt);
      expect(identical(port.commands.last, frozen), isTrue);
      expect(advances, ownReceipt ? 1 : 0);
      expect(round.requiresNewRound, !ownReceipt);
      expect(
          (await repository.evidenceSummary('a'))
              .activities[_activity.kind]!
              .completedSessions,
          1);
      expect(port.attemptedCommands, hasLength(1));
    });
  }

  for (final phase in ['prepare', 'issue']) {
    test('ambiguous $phase start details expire without issuing a replacement',
        () async {
      final round = driver();
      port.losePrepareReply = phase == 'prepare';
      port.loseIssueReply = phase == 'issue';
      expect(
          await round.start(
              learnerId: 'a', activity: _activity, plannedItemCount: 1),
          isFalse);
      expect(round.session, isNull);
      expect(round.hasPending, isTrue);
      now = now.add(const Duration(days: 90));
      expect(round.checkExpiry(), isTrue);
      await round.reconcile();
      await Future<void>.delayed(Duration.zero);
      expect(round.session, isNull);
      expect(round.hasPending, isFalse);
      expect(round.requiresNewRound, isTrue);
      expect(await round.retry(), isFalse);
      expect(port.prepares, 1);
      expect(port.issues, phase == 'prepare' ? 0 : 1);
      expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
      expect((await repository.evidenceSummary('a')).activities, isEmpty);
    });
  }

  test('late prepare reply cannot activate after its local deadline', () async {
    final round = driver();
    port.prepareEntered = Completer<void>();
    port.prepareBarrier = Completer<void>();
    final pending =
        round.start(learnerId: 'a', activity: _activity, plannedItemCount: 1);
    await port.prepareEntered!.future;
    now = now.add(const Duration(days: 90));
    round.checkExpiry();
    port.prepareBarrier!.complete();
    expect(await pending, isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(port.issues, 0);
    expect(round.hasPending, isFalse);
    expect(round.session, isNull);
    expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
  });

  test('deferred resume reconciles on global unlock without another action',
      () async {
    final round = driver();
    await start(round);
    final id = round.session!.session.id;
    availability.value = true;
    await round.reconcile();
    expect(port.loads, 0);
    await repository
        .replaceAll([ChildProfile(id: 'b', ageBand: AgeBand.toddler)]);
    availability.value = false;
    await Future<void>.delayed(Duration.zero);
    expect(port.loads, 1);
    expect(round.requiresNewRound, isTrue);
    expect(round.session, isNull);
    expect(
        await repository
            .loadEvidenceSession(id)
            .then<Object>((v) => v, onError: (Object e) => e),
        isA<EvidenceExpired>());
    expect(port.prepares, 1);
  });

  test('replaying an old command retains newer snapshot without rewinding UI',
      () async {
    final round = driver();
    await start(round);
    port.loseAttemptReply = true;
    var advances = 0;
    await round.answer(
        promptId: 'one',
        target: 'ሀ',
        correct: true,
        onCommitted: () => advances++);
    final known =
        await repository.loadEvidenceSession(round.session!.session.id);
    final next = await repository.applyEvidenceCommand(
        DurableEvidenceCommand.beginPrompt(
            sessionId: known.session.id,
            expectedRevision: known.session.revision,
            promptId: 'two',
            item: known.prompt!.item));
    port.loseAttemptReply = false;
    expect(await round.retry(), isFalse);
    expect(round.session!.session.revision, next.next.session.revision);
    expect(round.session!.prompt!.id, 'two');
    expect(round.requiresNewRound, isTrue);
    expect(advances, 0);
    expect((await repository.loadMastery('a', 'ሀ')).attempts, 1);
  });

  test('unsupported repository capability rejects without a memory fallback',
      () async {
    final container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider
          .overrideWithValue(() async => _NoEvidence()),
    ]);
    addTearDown(container.dispose);
    await expectLater(container.read(learningEvidenceRepositoryProvider.future),
        throwsStateError);
  });

  testWidgets(
      'mounted resume drops expired raw details and prunes before reuse',
      (tester) async {
    final round = driver(binding: tester.binding);
    await start(round);
    await round.answer(
        promptId: 'one', target: 'ሀ', correct: true, onCommitted: () {});
    port.failAttempt = true;
    await round.answer(
        promptId: 'two', target: 'ሁ', correct: false, onCommitted: () {});
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListenableBuilder(
      listenable: round,
      builder: (context, _) => Column(children: [
        if (round.session != null) const Text('Retained round'),
        GameEvidenceStatus(
            driver: round, amharic: false, storageBusy: round.busy),
      ]),
    ))));
    expect(find.text('Retained round'), findsOneWidget);
    now = now.add(const Duration(days: 90));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Retained round'), findsNothing);
    expect(round.session, isNull);
    expect(round.hasPending, isFalse);
    expect(database.select('SELECT * FROM learning_sessions'), isEmpty);
    expect(
        (await repository.evidenceSummary('a'))
            .activities[_activity.kind]!
            .attempts,
        1);
    expect(port.prepares, 1);
    round.dispose();
    drivers.remove(round);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
