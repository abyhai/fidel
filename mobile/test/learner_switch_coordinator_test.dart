@TestOn('vm')
library;

import 'dart:async';

import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/games/framework/game_registry.dart';
import 'package:fidel_kids/core/games/framework/game_round.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/evidence_game_driver.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/reading/vocabulary.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/features/games/game_lifecycle_controls.dart';
import 'package:fidel_kids/features/games/learner_switch_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/fault_learning_repository.dart';

/// Failures surround real SQLite operations, never fabricated receipts.
class _Port extends FaultLearningRepository {
  _Port(super.delegate);
  DurableEvidenceCommandKind? failKind, loseKind;
  bool failIssue = false, loseIssue = false;
  int prepares = 0;
  final issued = <SessionIssueCommand>[];
  final observed = <DurableEvidenceCommand>[];
  Completer<void>? issueEntered, issueBarrier;
  Completer<void>? pruneEntered, pruneBarrier;

  @override
  Future<SessionIssueTicket> prepareEvidenceSession(String learnerId) {
    prepares++;
    return super.prepareEvidenceSession(learnerId);
  }

  @override
  Future<DurableEvidenceSession> issueEvidenceSession(
      SessionIssueCommand command) async {
    issued.add(command);
    if (issueEntered?.isCompleted == false) issueEntered!.complete();
    if (issueBarrier != null) await issueBarrier!.future;
    if (failIssue) throw StateError('Synthetic issue failure before commit');
    final saved = await super.issueEvidenceSession(command);
    if (loseIssue) throw StateError('Synthetic issue acknowledgement lost');
    return saved;
  }

  @override
  Future<EvidenceReduction> applyEvidenceCommand(
      DurableEvidenceCommand command) async {
    observed.add(command);
    if (command.kind == failKind) {
      throw StateError('Synthetic failure before commit');
    }
    final result = await super.applyEvidenceCommand(command);
    if (command.kind == loseKind) {
      throw StateError('Synthetic reply lost after commit');
    }
    return result;
  }

  @override
  Future<int> pruneEvidence() async {
    if (pruneEntered?.isCompleted == false) pruneEntered!.complete();
    if (pruneBarrier != null) await pruneBarrier!.future;
    return super.pruneEvidence();
  }
}

class _Fixture {
  _Fixture() {
    repository = SqliteProfileRepository(database, clock: () => now);
    port = _Port(repository);
    coordinator = LearnerSwitchCoordinator(
      isForegroundFamilyRequester: (token) =>
          identical(token, familyToken) && foreground,
      activeLearnerId: () => snapshot.preferences.activeProfileId,
      learnerExists: (id) =>
          snapshot.profiles.any((profile) => profile.id == id),
      storageBusy: () => preferenceBusy || writes != 0,
      selectLearner: (id) async {
        selections++;
        if (selectionEntered?.isCompleted == false) {
          selectionEntered!.complete();
        }
        if (selectionBarrier != null) await selectionBarrier!.future;
        if (failSelection) return false;
        await port.selectActiveProfile(id);
        snapshot = await port.loadJourney();
        return true;
      },
      onChanged: (state) => changed?.call(state),
    );
  }
  final Database database = sqlite3.openInMemory();
  late final SqliteProfileRepository repository;
  late final _Port port;
  late JourneySnapshot snapshot;
  late final LearnerSwitchCoordinator coordinator;
  final Object familyToken = Object();
  bool foreground = true, preferenceBusy = false, failSelection = false;
  int writes = 0, selections = 0;
  DateTime now = DateTime.utc(2026, 12, 17);
  final owners = <_Owner>[];
  final drivers = <EvidenceGameDriver>[];
  final disposedDrivers = Set<EvidenceGameDriver>.identity();
  Completer<void>? selectionEntered, selectionBarrier;
  Completer<void>? writesSettled;
  void Function(LearnerSwitchState)? changed;

  static Future<_Fixture> create() async {
    final fixture = _Fixture();
    final a = ChildProfile(id: 'learnerA', ageBand: AgeBand.toddler);
    await fixture.repository.completeSetup(InitialJourneySetup(profile: a));
    await fixture.repository.replaceAll(
        [a, ChildProfile(id: 'learnerB', ageBand: AgeBand.preschool)]);
    fixture.snapshot = await fixture.repository.loadJourney();
    return fixture;
  }

  EvidenceGameDriver newDriver() {
    final driver = EvidenceGameDriver(
      load: () async => port,
      canMutate: () => writes == 0 && !preferenceBusy,
      reopen: () => writes == 0 && !preferenceBusy,
      clock: () => now,
      beginWrite: () {
        if (writes == 0) writesSettled = Completer<void>();
        writes++;
        return () {
          writes--;
          if (writes == 0 && writesSettled?.isCompleted == false) {
            writesSettled!.complete();
          }
        };
      },
      onPracticeCommit: () {},
    );
    drivers.add(driver);
    return driver;
  }

  _Owner owner({bool optIn = true}) {
    final owner = _Owner(this, optIn: optIn);
    owners.add(owner);
    return owner;
  }

  Future<bool> requestB() =>
      coordinator.request('learnerB', requester: familyToken);
  LearnerSwitchRequest get request => coordinator.state.request!;
  int get sessions => database
      .select(
          "SELECT count(*) AS n FROM learning_sessions WHERE record_type = 'session'")
      .single['n'] as int;
  void disposeDriver(EvidenceGameDriver driver) {
    if (disposedDrivers.add(driver)) driver.dispose();
  }

  Future<void> close() async {
    for (final barrier in [
      port.commandBarrier,
      port.issueBarrier,
      port.pruneBarrier,
      selectionBarrier,
      ...owners.map((owner) => owner.claimBarrier)
    ]) {
      if (barrier != null && !barrier.isCompleted) barrier.complete();
    }
    if (writes != 0) await writesSettled!.future;
    await Future<void>.delayed(Duration.zero);
    for (final owner in owners) {
      owner.unregister();
      owner.round?.invalidate();
    }
    for (final driver in drivers) {
      disposeDriver(driver);
    }
    port.close();
  }
}

/// Simulates only the mounted-owner port. Actual AppShell/Profile/Chooser/four
/// screen registration and their visual reset behavior are a separate slice.
class _Owner implements LearnerSwitchParticipant {
  _Owner(this.fixture, {required bool optIn}) {
    driver = fixture.newDriver();
    bridge = GameLifecycleBridge(
      driver: () => driver,
      round: () => round,
      storageBusy: () => fixture.preferenceBusy || fixture.writes != 0,
      mounted: () => mounted,
      active: () => visible,
      refresh: () {},
      reject: (candidate) {
        candidate.invalidate();
        rejections++;
      },
      switchOwnerIdentity: optIn ? ownerIdentity : null,
    );
    unregister = fixture.coordinator.register(this);
  }
  final _Fixture fixture;
  @override
  final Object ownerIdentity = Object();
  late EvidenceGameDriver driver;
  late final GameLifecycleBridge bridge;
  late final void Function() unregister;
  GameRound? round;
  String? launchLearnerId;
  bool unknownBinding = false;
  bool mounted = true, visible = false, probeClaims = false;
  int resets = 0, rejections = 0;
  int presentationPosition = 4;
  Completer<void>? claimEntered, claimBarrier;
  LearnerSwitchCapability? capturedCapability;
  void Function()? onReset;
  @override
  Object get driverIdentity => driver;
  @override
  String? get presentationLearnerId => unknownBinding
      ? null
      : driver.learnerId ?? (driver.requiresNewRound ? null : launchLearnerId);
  @override
  LearnerSwitchParticipantState get switchState {
    driver.checkExpiry(notify: false);
    if (driver.busy) return LearnerSwitchParticipantState.busy;
    if (driver.hasPending) return LearnerSwitchParticipantState.pending;
    if (driver.requiresNewRound ||
        round?.invalidated == true ||
        driver.session?.session.terminal == true) {
      return LearnerSwitchParticipantState.safe;
    }
    if (driver.session != null || round != null) {
      return LearnerSwitchParticipantState.live;
    }
    return LearnerSwitchParticipantState.idle;
  }

  Future<bool> start({String definition = 'detective', int length = 3}) async {
    launchLearnerId = 'learnerA';
    final configuration = switch (definition) {
      'family-train' => const FamilyTrainConfiguration(),
      'word-builder' => WordBuilderConfiguration(vocabulary.first),
      _ => MatchingConfiguration(ageBand: AgeBand.toddler, length: length),
    };
    final candidate = GameRegistry.current.require(definition).createRound(
        configuration,
        random: SeededGameRandom(42),
        clock: () => fixture.now);
    final writing = driver;
    return writing.start(
        learnerId: 'learnerA',
        activity: candidate.activity,
        plannedItemCount: candidate.plannedItemCount,
        onCommitted: () {
          candidate.bind(writing.session!);
          round = candidate;
        });
  }

  Future<bool> answer({bool correct = true}) {
    final game = round!;
    final prompt = game.currentPrompt!;
    final choice = prompt.choices.firstWhere((choice) =>
        choice.enabled && (choice.glyph == prompt.targetGlyph) == correct);
    final evaluated = game.evaluate(choice.id, prompt: prompt)!;
    final writing = driver;
    return writing.answer(
        promptId: prompt.id,
        target: prompt.targetGlyph,
        correct: evaluated.correct,
        onCommitted: () =>
            game.acknowledgeAnswer(evaluated, committed: writing.session!));
  }

  Future<void> hint() async {
    final game = round!;
    final prompt = game.currentPrompt!;
    final writing = driver;
    expect(
        await writing.hint(
            promptId: prompt.id,
            target: prompt.targetGlyph,
            onCommitted: () =>
                game.acknowledgeHint(prompt, committed: writing.session!)),
        isTrue);
  }

  Future<void> finish() async {
    while (!round!.finished) {
      if (round!.awaitingAdvance) round!.advance();
      expect(await answer(), isTrue);
    }
  }

  @override
  Future<bool> retryForSwitch(LearnerSwitchCapability capability) async {
    capturedCapability = capability;
    if (probeClaims) {
      expect(
          capability.claim(
              owner: Object(),
              driver: driver,
              action: LearnerSwitchAction.retry),
          isFalse);
      expect(
          capability.claim(
              owner: ownerIdentity,
              driver: Object(),
              action: LearnerSwitchAction.retry),
          isFalse);
      expect(
          capability.claim(
              owner: ownerIdentity,
              driver: driver,
              action: LearnerSwitchAction.retire),
          isFalse);
    }
    final result = await bridge.retryForLearnerSwitch(capability);
    if (probeClaims) {
      expect(
          capability.claim(
              owner: ownerIdentity,
              driver: driver,
              action: LearnerSwitchAction.retry),
          isFalse);
    }
    return result;
  }

  @override
  Future<bool> retireForSwitch(LearnerSwitchCapability capability) async {
    capturedCapability = capability;
    if (claimEntered?.isCompleted == false) claimEntered!.complete();
    if (claimBarrier != null) await claimBarrier!.future;
    return bridge.retireForLearnerSwitch(capability);
  }

  @override
  bool resetAfterSwitch(Object expectedDriver) {
    if (!mounted ||
        !identical(expectedDriver, driver) ||
        switchState == LearnerSwitchParticipantState.busy ||
        switchState == LearnerSwitchParticipantState.pending ||
        switchState == LearnerSwitchParticipantState.live) {
      return false;
    }
    bridge.clear();
    launchLearnerId = null;
    round?.invalidate();
    round = null;
    fixture.disposeDriver(driver);
    driver = fixture.newDriver();
    presentationPosition = 0;
    resets++;
    onReset?.call();
    return true;
  }
}

void main() {
  late _Fixture fixture;
  setUp(() async {
    fixture = await _Fixture.create();
  });
  tearDown(() async {
    await fixture.close();
  });

  test(
      'only a composition-registered foreground Family token can request writes',
      () async {
    final owner = fixture.owner();
    await owner.start();
    expect(await fixture.coordinator.request('learnerB', requester: Object()),
        isFalse);
    fixture.foreground = false;
    expect(await fixture.requestB(), isFalse);
    expect(fixture.port.observed, isEmpty);
    expect(fixture.selections, 0);
    expect(owner.resets, 0);
    expect(await owner.bridge.pause(owner.bridge.stamp()), isFalse);
    expect(fixture.port.observed, isEmpty);
  });

  test('same learner selection leaves its pending action and view intact',
      () async {
    final owner = fixture.owner();
    await owner.start();
    fixture.port.failAttempt = true;
    expect(await owner.answer(), isFalse);
    expect(
        await fixture.coordinator
            .request('learnerA', requester: fixture.familyToken),
        isTrue);
    expect(owner.driver.hasPending, isTrue);
    expect(owner.resets, 0);
    expect(fixture.selections, 0);
    expect(fixture.sessions, 1);
  });

  test(
      'idle publication cancellation never dereferences or runs a cancelled request',
      () async {
    fixture.owner();
    fixture.changed = (state) {
      if (state.phase == LearnerSwitchPhase.idle && state.request != null) {
        fixture.coordinator.cancel(state.request!);
      }
    };
    expect(await fixture.requestB(), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.cancelled);
    expect(fixture.selections, 0);
  });

  test('idle publication replacement never lets the old call run the new token',
      () async {
    fixture.owner();
    var replaced = false;
    Future<bool>? replacement;
    fixture.changed = (state) {
      if (!replaced &&
          state.phase == LearnerSwitchPhase.idle &&
          state.request != null) {
        replaced = true;
        fixture.coordinator.cancel(state.request!);
        replacement = fixture.coordinator
            .request('learnerA', requester: fixture.familyToken);
      }
    };
    expect(await fixture.requestB(), isFalse);
    expect(await replacement!, isTrue);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.completed);
    expect(fixture.coordinator.state.request, isNull);
    expect(fixture.selections, 0);
  });

  test(
      'live hidden round requires explicit confirmation then ACK before selection',
      () async {
    final owner = fixture.owner();
    await owner.start();
    final original = owner.round!;
    final id = original.session!.id;
    expect(await fixture.requestB(), isFalse);
    expect(
        fixture.coordinator.state.phase, LearnerSwitchPhase.needsConfirmation);
    expect(fixture.port.observed, isEmpty);
    expect(await fixture.coordinator.confirm(fixture.request), isTrue);
    expect((await fixture.repository.loadEvidenceSession(id)).session.status,
        LearningSessionStatus.abandoned);
    expect(original.invalidated, isTrue);
    expect(owner.resets, 1);
    expect(owner.round, isNull);
    expect(fixture.snapshot.activeProfile!.id, 'learnerB');
    expect((await fixture.repository.evidenceSummary('learnerA')).activities,
        isEmpty);
  });

  test(
      'all four completed owner views and idle views clear without terminal abandon',
      () async {
    final owners = <_Owner>[];
    for (final definition in [
      'detective',
      'personalized-practice',
      'family-train',
      'word-builder'
    ]) {
      final owner = fixture.owner();
      owners.add(owner);
      await owner.start(definition: definition, length: 1);
      await owner.finish();
    }
    final idle = fixture.owner();
    owners.add(idle);
    final commands = fixture.port.observed.length;
    expect(await fixture.requestB(), isTrue);
    expect(
        owners.every((owner) =>
            owner.round == null &&
            owner.resets == 1 &&
            owner.presentationPosition == 0),
        isTrue);
    expect(fixture.port.observed, hasLength(commands));
    expect(
        fixture.port.observed.where(
            (command) => command.kind == DurableEvidenceCommandKind.abandon),
        isEmpty);
    expect(fixture.sessions, 4);
    final summary = await fixture.repository.evidenceSummary('learnerA');
    expect(
        summary.activities.values
            .every((activity) => activity.completedSessions == 1),
        isTrue);
  });

  for (final lost in [false, true]) {
    test(
        'pending wrong remains that exact wrong outcome before switching: lost $lost',
        () async {
      final owner = fixture.owner();
      await owner.start();
      fixture.port.failAttempt = !lost;
      fixture.port.loseAttemptReply = lost;
      expect(await owner.answer(correct: false), isFalse);
      final command = fixture.port.observed.last;
      final id = owner.driver.session!.session.id;
      expect(await fixture.requestB(), isFalse);
      final request = fixture.request;
      expect(await fixture.requestB(), isFalse);
      expect(fixture.coordinator.state.request, same(request));
      fixture.port.failAttempt = false;
      fixture.port.loseAttemptReply = false;
      expect(await fixture.coordinator.retry(request), isFalse);
      expect(identical(fixture.port.observed.last, command), isTrue);
      expect(
          (await fixture.repository.loadEvidenceSession(id))
              .attempts
              .single
              .result
              .correct,
          isFalse);
      expect(owner.round!.completedItemCount, 0);
      expect(await fixture.coordinator.confirm(request), isTrue);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.detective]!;
      expect([
        summary.attempts,
        summary.incorrect,
        summary.independentCorrect,
        summary.assistedCorrect,
        summary.completedSessions
      ], [
        1,
        1,
        0,
        0,
        0
      ]);
    });

    test(
        'pending start has no round yet, resolves same issue before retirement: lost $lost',
        () async {
      final owner = fixture.owner();
      fixture.port.failIssue = !lost;
      fixture.port.loseIssue = lost;
      expect(await owner.start(), isFalse);
      expect(owner.round, isNull);
      expect(owner.driver.hasPending, isTrue);
      final issue = fixture.port.issued.single;
      expect(await fixture.requestB(), isFalse);
      expect(
          fixture.coordinator.state.phase, LearnerSwitchPhase.waitingForSave);
      expect(fixture.selections, 0);
      fixture.port.failIssue = false;
      fixture.port.loseIssue = false;
      expect(await fixture.coordinator.retry(fixture.request), isFalse);
      expect(fixture.coordinator.state.phase,
          LearnerSwitchPhase.needsConfirmation);
      expect(
          fixture.coordinator
              .isRequestFor(fixture.request, fixture.familyToken),
          isTrue);
      expect(
          fixture.coordinator.isRequestFor(fixture.request, Object()), isFalse);
      expect(identical(fixture.port.issued.last, issue), isTrue);
      expect(fixture.port.prepares, 1);
      expect(fixture.sessions, 1);
      expect(await fixture.coordinator.confirm(fixture.request), isTrue);
      expect(owner.resets, 1);
      expect((await fixture.repository.evidenceSummary('learnerA')).activities,
          isEmpty);
    });

    test(
        'hint+wrong pending correct retains assistance and exact retry: lost $lost',
        () async {
      final owner = fixture.owner();
      await owner.start();
      await owner.hint();
      await owner.answer(correct: false);
      fixture.port.failAttempt = !lost;
      fixture.port.loseAttemptReply = lost;
      expect(await owner.answer(), isFalse);
      final original = fixture.port.observed.last;
      final id = owner.driver.session!.session.id;
      expect(await fixture.requestB(), isFalse);
      fixture.port.failAttempt = false;
      fixture.port.loseAttemptReply = false;
      owner.probeClaims = true;
      expect(await fixture.coordinator.retry(fixture.request), isFalse);
      expect(identical(fixture.port.observed.last, original), isTrue);
      final saved = await fixture.repository.loadEvidenceSession(id);
      expect(saved.attempts, hasLength(2));
      expect(
          saved.attempts.last.result.assistance, AssistanceLevel.hintAndRetry);
      expect(owner.round!.completedItemCount, 1);
      expect(fixture.snapshot.activeProfile!.id, 'learnerA');
      expect(await fixture.coordinator.confirm(fixture.request), isTrue);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.detective]!;
      expect([
        summary.attempts,
        summary.incorrect,
        summary.assistedCorrect,
        summary.independentCorrect,
        summary.completedSessions
      ], [
        2,
        1,
        1,
        0,
        0
      ]);
      expect((await fixture.repository.evidenceSummary('learnerB')).activities,
          isEmpty);
      expect(fixture.port.legacyWriteCount, 0);
    });

    test(
        'pending final finish resolves once and never becomes abandon: lost $lost',
        () async {
      final owner = fixture.owner();
      await owner.start(length: 1);
      fixture.port.failFinish = !lost;
      fixture.port.loseFinishReply = lost;
      expect(await owner.answer(), isFalse);
      final finish = fixture.port.observed.last;
      expect(finish.kind, DurableEvidenceCommandKind.finish);
      expect(owner.round!.finished, isFalse);
      expect(await fixture.requestB(), isFalse);
      fixture.port.failFinish = false;
      fixture.port.loseFinishReply = false;
      expect(await fixture.coordinator.retry(fixture.request), isTrue);
      expect(identical(fixture.port.observed.last, finish), isTrue);
      expect(
          fixture.port.observed.where(
              (command) => command.kind == DurableEvidenceCommandKind.abandon),
          isEmpty);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.detective]!;
      expect([
        summary.attempts,
        summary.independentCorrect,
        summary.completedSessions
      ], [
        1,
        1,
        1
      ]);
      expect(owner.resets, 1);
      expect(fixture.sessions, 1);
    });

    test(
        'failed abandon keeps exact queue and active learner until receipt: lost $lost',
        () async {
      final owner = fixture.owner();
      await owner.start();
      await owner.answer(correct: false);
      final id = owner.round!.session!.id;
      await fixture.requestB();
      final request = fixture.request;
      fixture.port.failKind = lost ? null : DurableEvidenceCommandKind.abandon;
      fixture.port.loseKind = lost ? DurableEvidenceCommandKind.abandon : null;
      expect(await fixture.coordinator.confirm(request), isFalse);
      final command = fixture.port.observed.last;
      expect(
          fixture.coordinator.state.phase, LearnerSwitchPhase.waitingForSave);
      expect(owner.round!.invalidated, isFalse);
      expect(fixture.snapshot.activeProfile!.id, 'learnerA');
      expect(owner.resets, 0);
      expect(
          (await fixture.repository.loadEvidenceSession(id)).session.status,
          lost
              ? LearningSessionStatus.abandoned
              : LearningSessionStatus.active);
      fixture.port.failKind = null;
      fixture.port.loseKind = null;
      expect(await fixture.coordinator.retry(request), isTrue);
      expect(identical(fixture.port.observed.last, command), isTrue);
      expect(
          fixture.port.observed.where(
              (value) => value.kind == DurableEvidenceCommandKind.abandon),
          hasLength(2));
      expect(owner.resets, 1);
      expect(fixture.selections, 1);
      final summary = (await fixture.repository.evidenceSummary('learnerA'))
          .activities[LearningActivityKind.detective]!;
      expect([summary.attempts, summary.incorrect, summary.completedSessions],
          [1, 1, 0]);
    });
  }

  for (final cancel in [false, true]) {
    test(
        'covered or cancelled request cannot claim a new abandon: cancel $cancel',
        () async {
      final owner = fixture.owner();
      await owner.start();
      await fixture.requestB();
      final request = fixture.request;
      owner.claimEntered = Completer<void>();
      owner.claimBarrier = Completer<void>();
      final switching = fixture.coordinator.confirm(request);
      await owner.claimEntered!.future;
      if (cancel) {
        fixture.coordinator.cancel(request);
      } else {
        fixture.foreground = false;
      }
      owner.claimBarrier!.complete();
      expect(await switching, isFalse);
      expect(fixture.port.observed, isEmpty);
      expect(fixture.selections, 0);
      expect(owner.resets, 0);
      expect(owner.round!.invalidated, isFalse);
      expect(await fixture.coordinator.confirm(request), isFalse);
    });

    test(
        'valid abandon ACK retires original after coverage/cancel without selection: cancel $cancel',
        () async {
      final owner = fixture.owner();
      await owner.start();
      final original = owner.round!;
      final id = original.session!.id;
      await fixture.requestB();
      final request = fixture.request;
      fixture.port.barrierKind = DurableEvidenceCommandKind.abandon;
      fixture.port.commandEntered = Completer<void>();
      fixture.port.commandBarrier = Completer<void>();
      final switching = fixture.coordinator.confirm(request);
      await fixture.port.commandEntered!.future;
      if (cancel) {
        fixture.coordinator.cancel(request);
      } else {
        fixture.foreground = false;
      }
      fixture.port.commandBarrier!.complete();
      expect(await switching, isFalse);
      expect(original.invalidated, isTrue);
      expect((await fixture.repository.loadEvidenceSession(id)).session.status,
          LearningSessionStatus.abandoned);
      expect(fixture.selections, 0);
      expect(owner.resets, 0);
      fixture.foreground = true;
      expect(await fixture.requestB(), isTrue);
      expect(owner.resets, 1);
      expect(fixture.port.observed, hasLength(1));
    });
  }

  test(
      'no opt-in, wrong requester and stale request cannot bypass ordinary bridge guards',
      () async {
    final owner = fixture.owner(optIn: false);
    await owner.start();
    await fixture.requestB();
    final request = fixture.request;
    expect(await fixture.coordinator.confirm(request), isFalse);
    expect(fixture.port.observed, isEmpty);
    final oldCapability = owner.capturedCapability!;
    expect(
        oldCapability.claim(
            owner: owner.ownerIdentity,
            driver: owner.driver,
            action: LearnerSwitchAction.retire),
        isFalse);
    var rechecked = false;
    fixture.changed = (state) {
      if (state.phase == LearnerSwitchPhase.retiring) {
        rechecked = true;
        expect(
            oldCapability.claim(
                owner: owner.ownerIdentity,
                driver: owner.driver,
                action: LearnerSwitchAction.retire),
            isFalse);
      }
    };
    expect(await fixture.coordinator.retry(request), isFalse);
    expect(rechecked, isTrue);
    fixture.coordinator.cancel(request);
    expect(await fixture.coordinator.retry(request), isFalse);
    expect(await owner.bridge.pause(owner.bridge.stamp()), isFalse);
    expect(fixture.selections, 0);
  });

  test(
      'selection failure retains completed view; retry clears without lifecycle writes',
      () async {
    final owner = fixture.owner();
    await owner.start(length: 1);
    await owner.finish();
    final original = owner.round!;
    final commands = fixture.port.observed.length;
    fixture.failSelection = true;
    expect(await fixture.requestB(), isFalse);
    final request = fixture.request;
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.failed);
    expect(owner.round, same(original));
    expect(owner.resets, 0);
    expect(fixture.snapshot.activeProfile!.id, 'learnerA');
    fixture.failSelection = false;
    expect(await fixture.coordinator.retry(request), isTrue);
    expect(owner.resets, 1);
    expect(owner.round, isNull);
    expect(fixture.port.observed, hasLength(commands));
    expect(fixture.sessions, 1);
  });

  test(
      'passive selection hydration retains original assessed binding and emits no lifecycle',
      () async {
    final owner = fixture.owner();
    await owner.start();
    await owner.answer();
    final original = owner.round!;
    final commands = fixture.port.observed.length;
    await fixture.repository.selectActiveProfile('learnerB');
    fixture.snapshot = await fixture.repository.loadJourney();
    expect(owner.round, same(original));
    expect(owner.round!.session!.learnerId, 'learnerA');
    expect(owner.resets, 0);
    expect(fixture.port.observed, hasLength(commands));
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.idle);
    expect((await fixture.repository.evidenceSummary('learnerB')).activities,
        isEmpty);
    await fixture.repository.selectActiveProfile(null);
    fixture.snapshot = await fixture.repository.loadJourney();
    expect(fixture.snapshot.activeProfile, isNull);
    expect(owner.round!.session!.learnerId, 'learnerA');
    expect(owner.resets, 0);
    expect(fixture.port.observed, hasLength(commands));
  });

  test(
      'explicit current B still retires retained A after passive preference hydration',
      () async {
    final owner = fixture.owner();
    await owner.start();
    await owner.answer();
    final id = owner.round!.session!.id;
    await fixture.repository.selectActiveProfile('learnerB');
    fixture.snapshot = await fixture.repository.loadJourney();
    final commands = fixture.port.observed.length;
    expect(owner.presentationLearnerId, 'learnerA');
    expect(await fixture.requestB(), isFalse);
    expect(
        fixture.coordinator.state.phase, LearnerSwitchPhase.needsConfirmation);
    expect(fixture.port.observed, hasLength(commands));
    expect(await fixture.coordinator.confirm(fixture.request), isTrue);
    expect((await fixture.repository.loadEvidenceSession(id)).session.status,
        LearningSessionStatus.abandoned);
    expect(owner.round, isNull);
    expect(owner.launchLearnerId, isNull);
    expect(owner.resets, 1);
    expect((await fixture.repository.evidenceSummary('learnerB')).activities,
        isEmpty);
  });

  for (final lost in [false, true]) {
    test(
        'passive B cannot relabel pending pre-issue A; explicit B resolves same start: lost $lost',
        () async {
      final owner = fixture.owner();
      fixture.port.failIssue = !lost;
      fixture.port.loseIssue = lost;
      expect(await owner.start(), isFalse);
      final issue = fixture.port.issued.single;
      expect(owner.round, isNull);
      expect(owner.driver.learnerId, isNull);
      expect(owner.presentationLearnerId, 'learnerA');
      await fixture.repository.selectActiveProfile('learnerB');
      fixture.snapshot = await fixture.repository.loadJourney();
      expect(await fixture.requestB(), isFalse);
      expect(
          fixture.coordinator.state.phase, LearnerSwitchPhase.waitingForSave);
      fixture.port.failIssue = false;
      fixture.port.loseIssue = false;
      expect(await fixture.coordinator.retry(fixture.request), isFalse);
      expect(identical(fixture.port.issued.last, issue), isTrue);
      expect(fixture.port.prepares, 1);
      expect(owner.round!.session!.learnerId, 'learnerA');
      expect(await fixture.coordinator.confirm(fixture.request), isTrue);
      expect(owner.resets, 1);
      expect(owner.round, isNull);
      expect(fixture.sessions, 1);
      expect((await fixture.repository.evidenceSummary('learnerB')).activities,
          isEmpty);
    });
  }

  test(
      'unknown non-idle presentation cannot turn a pending save into same-ID no-op',
      () async {
    final owner = fixture.owner();
    await owner.start();
    fixture.port.failAttempt = true;
    await owner.answer();
    owner.unknownBinding = true;
    expect(
        await fixture.coordinator
            .request('learnerA', requester: fixture.familyToken),
        isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.waitingForSave);
    expect(owner.driver.hasPending, isTrue);
    expect(fixture.selections, 0);
    expect(owner.resets, 0);
  });

  test('duplicate owners or aliased drivers fail before a command or selection',
      () async {
    final first = fixture.owner();
    await first.start();
    expect(() => fixture.coordinator.register(first), throwsArgumentError);
    final second = fixture.owner();
    second.driver = first.driver;
    expect(await fixture.requestB(), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.failed);
    expect(fixture.port.observed, isEmpty);
    expect(fixture.selections, 0);
    expect(first.resets + second.resets, 0);
  });

  test(
      'an old unregister callback cannot remove a later same-owner registration',
      () async {
    final owner = fixture.owner();
    owner.unregister();
    final unregisterAgain = fixture.coordinator.register(owner);
    owner.unregister();
    expect(await fixture.requestB(), isTrue);
    expect(owner.resets, 1);
    unregisterAgain();
  });

  test('capability for a replaced driver cannot issue a fresh abandon',
      () async {
    final owner = fixture.owner();
    await owner.start();
    await fixture.requestB();
    owner.claimEntered = Completer<void>();
    owner.claimBarrier = Completer<void>();
    final switching = fixture.coordinator.confirm(fixture.request);
    await owner.claimEntered!.future;
    owner.round!.invalidate();
    owner.round = null;
    owner.driver = fixture.newDriver();
    owner.claimBarrier!.complete();
    expect(await switching, isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.failed);
    expect(fixture.port.observed, isEmpty);
    expect(fixture.selections, 0);
    expect(owner.resets, 0);
  });

  test(
      'target deletion cancels without abandonment or automatic sibling selection',
      () async {
    final owner = fixture.owner();
    await owner.start();
    await fixture.requestB();
    final request = fixture.request;
    await fixture.repository.replaceAll([fixture.snapshot.profiles.first]);
    fixture.snapshot = await fixture.repository.loadJourney();
    expect(await fixture.coordinator.confirm(request), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.cancelled);
    expect(fixture.snapshot.activeProfile!.id, 'learnerA');
    expect(fixture.port.observed, isEmpty);
    expect(fixture.selections, 0);
  });

  test(
      'bound learner deletion clears without resurrection or an abandon command',
      () async {
    final owner = fixture.owner();
    await owner.start();
    await fixture.requestB();
    final request = fixture.request;
    await fixture.repository.replaceAll([fixture.snapshot.profiles.last]);
    fixture.snapshot = await fixture.repository.loadJourney();
    expect(fixture.snapshot.activeProfile, isNull);
    fixture.port.pruneEntered = Completer<void>();
    fixture.port.pruneBarrier = Completer<void>();
    await owner.driver.reconcile();
    await fixture.port.pruneEntered!.future;
    expect(owner.driver.busy, isTrue);
    expect(fixture.writes, 1);
    expect(await fixture.coordinator.confirm(request), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.blocked);
    expect(fixture.coordinator.state.request, same(request));
    expect(fixture.selections, 0);
    expect(fixture.port.observed, isEmpty);
    final drained = fixture.writesSettled!.future;
    fixture.port.pruneBarrier!.complete();
    await drained;
    expect(owner.driver.busy, isFalse);
    expect(fixture.writes, 0);
    expect(await fixture.coordinator.retry(request), isTrue,
        reason:
            '${fixture.coordinator.state.phase}: ${fixture.coordinator.state.cause}');
    expect(fixture.sessions, 0);
    expect(fixture.port.observed, isEmpty);
    expect(owner.round, isNull);
    expect(owner.resets, 1);
    expect((await fixture.repository.evidenceSummary('learnerB')).activities,
        isEmpty);
  });

  test('expired pending action is pruned, never replayed, while summaries stay',
      () async {
    final owner = fixture.owner();
    await owner.start();
    await owner.answer(correct: false);
    fixture.port.failAttempt = true;
    await owner.answer();
    await fixture.requestB();
    final request = fixture.request;
    final commands = fixture.port.observed.length;
    fixture.now = fixture.now.add(evidenceDetailRetention);
    owner.driver.checkExpiry();
    await Future<void>.delayed(Duration.zero);
    expect(owner.driver.hasPending, isFalse);
    expect(await fixture.coordinator.retry(request), isTrue);
    expect(fixture.port.observed, hasLength(commands));
    expect(fixture.sessions, 0);
    final summary = (await fixture.repository.evidenceSummary('learnerA'))
        .activities[LearningActivityKind.detective]!;
    expect([summary.attempts, summary.incorrect, summary.completedSessions],
        [1, 1, 0]);
    expect(owner.resets, 1);
  });

  test(
      'in-flight pending start blocks selection until explicit retry and confirmation',
      () async {
    final owner = fixture.owner();
    fixture.port.issueEntered = Completer<void>();
    fixture.port.issueBarrier = Completer<void>();
    final starting = owner.start();
    await fixture.port.issueEntered!.future;
    expect(owner.round, isNull);
    expect(await fixture.requestB(), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.blocked);
    fixture.port.issueBarrier!.complete();
    expect(await starting, isTrue);
    expect(await fixture.coordinator.retry(fixture.request), isFalse);
    expect(
        fixture.coordinator.state.phase, LearnerSwitchPhase.needsConfirmation);
    expect(await fixture.coordinator.confirm(fixture.request), isTrue);
    expect(fixture.port.prepares, 1);
    expect(fixture.sessions, 1);
  });

  test(
      'late selection ACK cleans original safe views but never clears a newer driver',
      () async {
    final owner = fixture.owner();
    await owner.start(length: 1);
    await owner.finish();
    fixture.selectionEntered = Completer<void>();
    fixture.selectionBarrier = Completer<void>();
    final switching = fixture.requestB();
    await fixture.selectionEntered!.future;
    final old = owner.driver;
    owner.driver = fixture.newDriver();
    fixture.selectionBarrier!.complete();
    expect(await switching, isFalse);
    expect(fixture.coordinator.state.selectionCommitted, isTrue);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.failed);
    expect(fixture.snapshot.activeProfile!.id, 'learnerB');
    expect(owner.resets, 0);
    expect(identical(owner.driver, old), isFalse);
  });

  test('coverage before selection publication issues no preference write',
      () async {
    final owner = fixture.owner();
    fixture.changed = (state) {
      if (state.phase == LearnerSwitchPhase.selecting) {
        fixture.foreground = false;
      }
    };
    expect(await fixture.requestB(), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.cancelled);
    expect(fixture.selections, 0);
    expect(owner.resets, 0);
    expect(fixture.snapshot.activeProfile!.id, 'learnerA');
  });

  test(
      'a newly registered live owner during selecting prevents any preference write',
      () async {
    final existing = fixture.owner();
    final lateOwner = fixture.owner();
    await lateOwner.start();
    lateOwner.unregister();
    void Function()? removeLate;
    fixture.changed = (state) {
      if (state.phase == LearnerSwitchPhase.selecting) {
        removeLate = fixture.coordinator.register(lateOwner);
      }
    };
    expect(await fixture.requestB(), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.failed);
    expect(fixture.selections, 0);
    expect(fixture.port.observed, isEmpty);
    expect(fixture.snapshot.activeProfile!.id, 'learnerA');
    expect(existing.resets + lateOwner.resets, 0);
    removeLate?.call();
  });

  test('cleanup registration reentrancy never reports all owner views cleared',
      () async {
    final first = fixture.owner();
    final second = fixture.owner();
    _Owner? lateOwner;
    first.onReset = () => lateOwner = fixture.owner();
    expect(await fixture.requestB(), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.failed);
    expect(fixture.coordinator.state.selectionCommitted, isTrue);
    expect(fixture.snapshot.activeProfile!.id, 'learnerB');
    expect(first.resets, 1);
    expect(second.resets, 0);
    expect(lateOwner!.resets, 0);
    expect(fixture.port.observed, isEmpty);
  });

  test(
      'completed request is released before publication and old cancellation cannot revive it',
      () async {
    final owner = fixture.owner();
    LearnerSwitchRequest? captured;
    fixture.changed = (state) {
      if (state.phase == LearnerSwitchPhase.idle) captured = state.request;
      if (state.phase == LearnerSwitchPhase.completed) {
        expect(state.request, isNull);
        fixture.coordinator.cancel(captured!);
      }
    };
    expect(await fixture.requestB(), isTrue);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.completed);
    expect(fixture.coordinator.state.request, isNull);
    expect(fixture.coordinator.state.selectionCommitted, isTrue);
    expect(fixture.snapshot.activeProfile!.id, 'learnerB');
    expect(owner.resets, 1);
  });

  test(
      'completion publication registration fails closed with committed selection truthful',
      () async {
    final owner = fixture.owner();
    _Owner? lateOwner;
    fixture.changed = (state) {
      if (state.phase == LearnerSwitchPhase.completed) {
        lateOwner = fixture.owner();
      }
    };
    expect(await fixture.requestB(), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.failed);
    expect(fixture.coordinator.state.selectionCommitted, isTrue);
    expect(owner.resets, 1);
    expect(lateOwner!.resets, 0);
    expect(fixture.port.observed, isEmpty);
  });

  test(
      'cancelled in-flight selection ACK still clears original safe view without new writes',
      () async {
    final owner = fixture.owner();
    fixture.selectionEntered = Completer<void>();
    fixture.selectionBarrier = Completer<void>();
    final switching = fixture.requestB();
    await fixture.selectionEntered!.future;
    fixture.coordinator.cancel(fixture.request);
    fixture.selectionBarrier!.complete();
    expect(await switching, isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.cancelled);
    expect(fixture.coordinator.state.selectionCommitted, isTrue);
    expect(fixture.snapshot.activeProfile!.id, 'learnerB');
    expect(owner.resets, 1);
    expect(fixture.port.observed, isEmpty);
  });

  test(
      'explicit read-only reconciliation clears removed waiting and failed targets',
      () async {
    final owner = fixture.owner();
    await owner.start();
    await fixture.requestB();
    await fixture.repository.replaceAll([fixture.snapshot.profiles.first]);
    fixture.snapshot = await fixture.repository.loadJourney();
    fixture.coordinator.reconcileLearners();
    expect(fixture.coordinator.state.request, isNull);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.cancelled);
    expect(fixture.selections, 0);
    expect(fixture.port.observed, isEmpty);
    await fixture.repository.replaceAll([
      ...fixture.snapshot.profiles,
      ChildProfile(id: 'learnerB', ageBand: AgeBand.preschool),
    ]);
    fixture.snapshot = await fixture.repository.loadJourney();
    fixture.failSelection = true;
    owner.round!.invalidate();
    owner.round = null;
    fixture.disposeDriver(owner.driver);
    owner.driver = fixture.newDriver();
    expect(await fixture.requestB(), isFalse);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.failed);
    await fixture.repository.replaceAll([fixture.snapshot.profiles.first]);
    fixture.snapshot = await fixture.repository.loadJourney();
    fixture.coordinator.reconcileLearners();
    expect(fixture.coordinator.state.request, isNull);
    expect(fixture.coordinator.state.phase, LearnerSwitchPhase.cancelled);
    expect(fixture.port.observed, isEmpty);
  });
}
