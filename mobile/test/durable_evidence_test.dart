import 'dart:convert';

import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/evidence_commit_contract.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:flutter_test/flutter_test.dart';

const nonce = '0123456789abcdef0123456789abcdef';
final instant = DateTime.utc(2026, 12, 17, 12);
final glyph = VersionedFidelCatalog.current.glyphs.first.reference;
final secondGlyph = VersionedFidelCatalog.current.glyphs[1].reference;

SessionIssueTicket ticket(
        {String learner = 'learnerA', int generation = 1, int ordinal = 1}) =>
    SessionIssueTicket(
        databaseNonce: nonce,
        nextOrdinal: ordinal,
        learnerId: learner,
        learnerGeneration: generation);
SessionIssueCommand issue(
        {String learner = 'learnerA',
        int generation = 1,
        int ordinal = 1,
        int planned = 1,
        LearningActivityKind kind =
            LearningActivityKind.personalizedPractice}) =>
    SessionIssueCommand(
        ticket:
            ticket(learner: learner, generation: generation, ordinal: ordinal),
        activity: LearningActivity(kind),
        curriculumVersion: VersionedFidelCatalog.currentVersion,
        plannedItemCount: planned);
DurableEvidenceSession fresh(
        {int planned = 1,
        LearningActivityKind kind = LearningActivityKind.personalizedPractice,
        String learner = 'learnerA'}) =>
    createEvidenceSession(
        issue(planned: planned, kind: kind, learner: learner), instant);
DurableEvidenceCommand begin(DurableEvidenceSession state,
        {String prompt = 'prompt-1', CurriculumItemReference? item}) =>
    DurableEvidenceCommand.beginPrompt(
        sessionId: state.session.id,
        expectedRevision: state.session.revision,
        promptId: prompt,
        item: item ?? glyph);
DurableEvidenceCommand answer(DurableEvidenceSession state, bool correct,
        {DateTime? occurredAt}) =>
    DurableEvidenceCommand.attempt(
        sessionId: state.session.id,
        expectedRevision: state.session.revision,
        correct: correct,
        occurredAt: occurredAt ?? instant);
DurableEvidenceCommand hint(DurableEvidenceSession state) =>
    DurableEvidenceCommand.hint(
        sessionId: state.session.id, expectedRevision: state.session.revision);
DurableEvidenceCommand finish(DurableEvidenceSession state) =>
    DurableEvidenceCommand.finish(
        sessionId: state.session.id,
        expectedRevision: state.session.revision,
        completedAt: instant);
Map<String, Object?> deep(Map<String, Object?> value) =>
    Map<String, Object?>.from(jsonDecode(jsonEncode(value)) as Map);

void main() {
  test(
      'metadata counters, observation and incarnation codecs are immutable and durable',
      () {
    final initial =
        EvidenceMetadata(databaseNonce: nonce, observedNow: instant);
    final updated = initial
        .allocateLearner()
        .issueNext()
        .observe(instant.add(const Duration(days: 1)));
    expect(initial.lastSessionOrdinal, 0);
    expect(initial.lastLearnerGeneration, 0);
    expect(updated.lastSessionOrdinal, 1);
    expect(updated.lastLearnerGeneration, 1);
    expect(updated.observe(instant).observedNow, updated.observedNow);
    expect(
        EvidenceMetadata.fromJson(updated.toJson()).toJson(), updated.toJson());
    final incarnation =
        EvidenceLearnerIncarnation(profileId: 'learnerA', generation: 1);
    expect(EvidenceLearnerIncarnation.fromJson(incarnation.toJson()).toJson(),
        incarnation.toJson());
  });

  test(
      'ticket binding distinguishes a reused profile ID with a fresh incarnation',
      () {
    expect(ticket().sessionId, 'e.$nonce.1');
    expect(ticket().matches(SessionIssueTicket.fromJson(ticket().toJson())),
        isTrue);
    expect(ticket().matches(ticket(generation: 2)), isFalse);
    expect(ticket().matches(ticket(learner: 'learnerB')), isFalse);
    expect(ticket().matches(ticket(ordinal: 2)), isFalse);
    final command = issue();
    expect(command.matches(SessionIssueCommand.fromJson(command.toJson())),
        isTrue);
    expect(command.matches(issue(planned: 2)), isFalse);
    expect(fresh().matchesIssue(command), isTrue);
  });

  test(
      'reservation and session detail expire at the exact absolute 90-day boundary',
      () {
    final reservation =
        EvidenceSessionReservation(ticket: ticket(), reservedAt: instant);
    final state = createEvidenceSession(issue(), reservation.reservedAt);
    expect(reservation.sessionId, state.session.id);
    expect(reservation.expiresAt, instant.add(const Duration(days: 90)));
    expect(state.expiresAt, reservation.expiresAt);
    expect(state.expiresAtMs, reservation.expiresAtMs);
    final before = state.expiresAt.subtract(const Duration(milliseconds: 1));
    expect(() => reservation.requireLive(before), returnsNormally);
    expect(() => state.requireLive(before), returnsNormally);
    expect(() => reservation.requireLive(state.expiresAt),
        throwsA(isA<EvidenceExpired>()));
    expect(() => state.requireLive(state.expiresAt),
        throwsA(isA<EvidenceExpired>()));
    final roundtrip = EvidenceSessionReservation.fromJson(reservation.toJson());
    expect(roundtrip.toJson(), reservation.toJson());
    expect(
        () =>
            roundtrip.requireLive(state.expiresAt.add(const Duration(days: 1))),
        throwsA(isA<EvidenceExpired>()));
  });

  test('observed clock rollback and session activity never renew retention',
      () {
    final state = fresh();
    var metadata =
        EvidenceMetadata(databaseNonce: nonce, observedNow: state.expiresAt);
    metadata = metadata.observe(instant);
    expect(() => state.requireLive(metadata.observedNow),
        throwsA(isA<EvidenceExpired>()));
    var changed = reduceEvidenceCommand(state, begin(state)).next;
    changed = reduceEvidenceCommand(changed, hint(changed)).next;
    changed = reduceEvidenceCommand(changed, answer(changed, true)).next;
    expect(changed.expiresAt, state.expiresAt);
    final restored = DurableEvidenceSession.fromJson(changed.toJson());
    expect(restored.expiresAt, state.expiresAt);
    expect(() => restored.requireLive(state.expiresAt),
        throwsA(isA<EvidenceExpired>()));
  });

  test('new records use exact string tags and reject malformed future versions',
      () {
    final records =
        <(Map<String, Object?>, Object Function(Map<String, Object?>))>[
      (
        EvidenceMetadata(databaseNonce: nonce, observedNow: instant).toJson(),
        EvidenceMetadata.fromJson
      ),
      (
        EvidenceLearnerIncarnation(profileId: 'learnerA', generation: 1)
            .toJson(),
        EvidenceLearnerIncarnation.fromJson
      ),
      (ticket().toJson(), SessionIssueTicket.fromJson),
      (issue().toJson(), SessionIssueCommand.fromJson),
      (
        EvidenceSessionReservation(ticket: ticket(), reservedAt: instant)
            .toJson(),
        EvidenceSessionReservation.fromJson
      ),
      (begin(fresh()).toJson(), DurableEvidenceCommand.fromJson),
      (fresh().toJson(), DurableEvidenceSession.fromJson),
      (
        LearnerEvidenceSummary(learnerId: 'learnerA').toJson(),
        LearnerEvidenceSummary.fromJson
      ),
      (
        EvidenceActivitySummary(
                learnerId: 'learnerA', activity: issue().activity)
            .toJson(),
        EvidenceActivitySummary.fromJson
      ),
    ];
    for (final (record, decode) in records) {
      final currentVersion = record.containsKey('adventure') ? '3' : '1';
      expect(record['schemaVersion'], currentVersion);
      for (final version in <Object?>[
        1,
        1.0,
        true,
        null,
        if (currentVersion == '1') '2',
        '4',
        '01'
      ]) {
        expect(() => decode({...record, 'schemaVersion': version}),
            throwsFormatException);
      }
      expect(() => decode({...record, 'extra': true}), throwsFormatException);
      expect(() => decode({...record}..remove('schemaVersion')),
          throwsFormatException);
    }
  });

  test('identity, counters, nonfinite values and clock ranges fail closed', () {
    expect(
        () => EvidenceMetadata(
            databaseNonce: 'not-a-database-nonce', observedNow: instant),
        throwsFormatException);
    expect(
        () => EvidenceMetadata(
                databaseNonce: nonce,
                lastSessionOrdinal: 9007199254740991,
                observedNow: instant)
            .issueNext(),
        throwsFormatException);
    expect(
        () => EvidenceMetadata(
                databaseNonce: nonce,
                lastLearnerGeneration: 9007199254740991,
                observedNow: instant)
            .allocateLearner(),
        throwsFormatException);
    for (final value in <Object>[
      -1,
      0.5,
      double.infinity,
      double.nan,
      9007199254740992,
      '1'
    ]) {
      expect(
          () => SessionIssueTicket.fromJson(
              {...ticket().toJson(), 'nextOrdinal': value}),
          throwsFormatException);
    }
    final normal = ticket().toJson();
    expect(
        SessionIssueTicket.fromJson({...normal, 'nextOrdinal': 1.0})
            .nextOrdinal,
        1);
    expect(() => EvidenceLearnerIncarnation(profileId: 'bad id', generation: 1),
        throwsFormatException);
    expect(
        () => EvidenceLearnerIncarnation(profileId: 'learnerA', generation: 0),
        throwsFormatException);
    expect(() => createEvidenceSession(issue(), DateTime(2026, 1, 1)),
        throwsFormatException);
    expect(
        () => createEvidenceSession(issue(),
            DateTime.fromMillisecondsSinceEpoch(8640000000000000, isUtc: true)),
        throwsFormatException);
    expect(
        () => DurableEvidenceCommand.hint(
            sessionId: 'e.$nonce.01', expectedRevision: 0),
        throwsFormatException);
    expect(
        () => DurableEvidenceCommand.hint(
            sessionId: ticket().sessionId, expectedRevision: 9007199254740991),
        throwsFormatException);
  });

  test('commands preserve exact kind-specific payload and deterministic slots',
      () {
    final state = fresh();
    final commands = [
      begin(state),
      hint(state),
      answer(state, false),
      DurableEvidenceCommand.pause(
          sessionId: state.session.id, expectedRevision: 0),
      DurableEvidenceCommand.interrupt(
          sessionId: state.session.id, expectedRevision: 0),
      DurableEvidenceCommand.resume(
          sessionId: state.session.id, expectedRevision: 0),
      DurableEvidenceCommand.abandon(
          sessionId: state.session.id, expectedRevision: 0),
      finish(state)
    ];
    for (final command in commands) {
      expect(command.id, '${state.session.id}.c.1');
      expect(DurableEvidenceCommand.fromJson(command.toJson()).matches(command),
          isTrue);
      expect(
          () => DurableEvidenceCommand.fromJson(
              {...command.toJson(), 'assistance': 'none'}),
          throwsFormatException);
    }
    expect(
        () => DurableEvidenceCommand.fromJson(
            {...answer(state, true).toJson()}..remove('occurredAtMs')),
        throwsFormatException);
    expect(
        () => DurableEvidenceCommand.fromJson(
            {...hint(state).toJson(), 'correct': true}),
        throwsFormatException);
    expect(
        () => DurableEvidenceCommand.fromJson(
            {...answer(state, true).toJson(), 'correct': 'true'}),
        throwsFormatException);
  });

  test(
      'only known current glyphs and observed non-exploration activities issue',
      () {
    expect(() => issue(kind: LearningActivityKind.exploration),
        throwsFormatException);
    expect(
        () => SessionIssueCommand(
            ticket: ticket(),
            activity: issue().activity,
            curriculumVersion: 'fidel-core-2',
            plannedItemCount: 1),
        throwsFormatException);
    expect(
        () => begin(fresh(),
            item: const CurriculumItemReference(
                curriculumVersion: 'fidel-core-1',
                kind: CurriculumItemKind.glyph,
                itemId: 'fidel.glyph.u1207')),
        throwsFormatException);
    expect(
        () => begin(fresh(),
            item: VersionedFidelCatalog.current.families.first.reference),
        throwsFormatException);
    expect(reduceEvidenceCommand(fresh(), begin(fresh())).next.prompt!.item,
        glyph);
    expect(VersionedFidelCatalog.current.approvedLessons, isEmpty);
  });

  test('each committed command advances once and exact replay does not rewind',
      () {
    final initial = fresh();
    final startCommand = begin(initial);
    final started = reduceEvidenceCommand(initial, startCommand);
    expect(initial.session.revision, 0);
    expect(started.next.session.revision, 1);
    final observed =
        reduceEvidenceCommand(started.next, answer(started.next, true));
    expect(observed.next.session.revision, 2);
    expect(observed.attempt!.id, '${initial.session.id}.a.1');
    expect(observed.attempt!.sequence, 1);
    final replay = reduceEvidenceCommand(observed.next, startCommand);
    expect(replay.replayed, isTrue);
    expect(replay.next, same(observed.next));
    expect(replay.next.session.revision, 2);
    expect(replay.attempt, isNull);
  });

  test('duplicate assessed command returns exact original evidence only once',
      () {
    final started = reduceEvidenceCommand(fresh(), begin(fresh())).next;
    final command = answer(started, true);
    final first = reduceEvidenceCommand(started, command);
    final replay = reduceEvidenceCommand(
        first.next, DurableEvidenceCommand.fromJson(command.toJson()));
    expect(replay.replayed, isTrue);
    expect(replay.next, same(first.next));
    expect(replay.attempt!.sameEvidence(first.attempt!), isTrue);
    expect(replay.next.attempts, hasLength(1));
    expect(replay.attempt!.result.independentlyCorrect, isTrue);
    expect(replay.projectsLegacyMastery, isFalse);
  });

  test(
      'conflicting slots, stale gaps and foreign session commands reject unchanged',
      () {
    final initial = fresh();
    final started = reduceEvidenceCommand(initial, begin(initial)).next;
    expect(() => reduceEvidenceCommand(started, hint(initial)),
        throwsA(isA<EvidenceConflict>()));
    expect(
        () => reduceEvidenceCommand(
            started,
            DurableEvidenceCommand.hint(
                sessionId: started.session.id, expectedRevision: 7)),
        throwsA(isA<EvidenceConflict>()));
    expect(
        () => reduceEvidenceCommand(
            started,
            DurableEvidenceCommand.hint(
                sessionId: ticket(ordinal: 2).sessionId, expectedRevision: 1)),
        throwsA(isA<EvidenceConflict>()));
    final command = answer(started, false);
    final saved = reduceEvidenceCommand(started, command).next;
    expect(() => reduceEvidenceCommand(saved, answer(started, true)),
        throwsA(isA<EvidenceConflict>()));
    expect(saved.attempts.single.result.correct, isFalse);
    expect(saved.session.revision, 2);
  });

  test('wrong and hint support stay sticky and reset only for the next prompt',
      () {
    var state = fresh(planned: 2);
    state = reduceEvidenceCommand(state, begin(state)).next;
    final wrong = reduceEvidenceCommand(state, answer(state, false));
    expect(wrong.attempt!.result.assistance, AssistanceLevel.none);
    state = wrong.next;
    expect(state.prompt!.priorIncorrect, isTrue);
    state = reduceEvidenceCommand(state, hint(state)).next;
    final corrected = reduceEvidenceCommand(state, answer(state, true));
    expect(corrected.attempt!.attemptNumber, 2);
    expect(corrected.attempt!.result.assistance, AssistanceLevel.hintAndRetry);
    expect(corrected.attempt!.result.independentlyCorrect, isFalse);
    state = reduceEvidenceCommand(corrected.next,
            begin(corrected.next, prompt: 'prompt-2', item: secondGlyph))
        .next;
    expect(state.prompt!.hintUsed, isFalse);
    expect(state.prompt!.priorIncorrect, isFalse);
    expect(state.prompt!.attemptCount, 0);
    final next = reduceEvidenceCommand(state, answer(state, true));
    expect(next.attempt!.result.independentlyCorrect, isTrue);
    expect(next.attempt!.attemptNumber, 1);
    expect(next.attempt!.sequence, 3);
  });

  test('new no-op support commands reject while their exact receipts replay',
      () {
    var state = fresh();
    state = reduceEvidenceCommand(state, begin(state)).next;
    final hinted = hint(state);
    state = reduceEvidenceCommand(state, hinted).next;
    expect(state.session.revision, 2);
    expect(() => reduceEvidenceCommand(state, hint(state)),
        throwsA(isA<EvidenceConflict>()));
    expect(reduceEvidenceCommand(state, hinted).replayed, isTrue);
    expect(state.receipts, hasLength(2));
    final interrupted = DurableEvidenceCommand.interrupt(
        sessionId: state.session.id, expectedRevision: state.session.revision);
    state = reduceEvidenceCommand(state, interrupted).next;
    expect(
        () => reduceEvidenceCommand(
            state,
            DurableEvidenceCommand.interrupt(
                sessionId: state.session.id,
                expectedRevision: state.session.revision)),
        throwsA(isA<EvidenceConflict>()));
    expect(reduceEvidenceCommand(state, interrupted).replayed, isTrue);
    expect(state.session.revision, 3);
    expect(state.receipts, hasLength(3));
    expect(state.prompt!.hintUsed, isTrue);
  });

  test('unresolved, repeated and over-plan prompts never become evidence', () {
    var state = fresh();
    expect(() => reduceEvidenceCommand(state, answer(state, true)),
        throwsA(isA<EvidenceConflict>()));
    state = reduceEvidenceCommand(state, begin(state)).next;
    expect(() => reduceEvidenceCommand(state, begin(state, prompt: 'skip')),
        throwsA(isA<EvidenceConflict>()));
    state = reduceEvidenceCommand(state, answer(state, true)).next;
    expect(() => reduceEvidenceCommand(state, answer(state, true)),
        throwsA(isA<EvidenceConflict>()));
    expect(() => reduceEvidenceCommand(state, hint(state)),
        throwsA(isA<EvidenceConflict>()));
    expect(() => reduceEvidenceCommand(state, begin(state, prompt: 'extra')),
        throwsA(isA<EvidenceConflict>()));
    var two = fresh(planned: 2);
    two = reduceEvidenceCommand(two, begin(two)).next;
    two = reduceEvidenceCommand(two, answer(two, true)).next;
    expect(() => reduceEvidenceCommand(two, begin(two)),
        throwsA(isA<EvidenceConflict>()));
  });

  test('pause, interruption and resumption preserve binding and prompt support',
      () {
    var state = fresh();
    state = reduceEvidenceCommand(state, begin(state)).next;
    state = reduceEvidenceCommand(state, hint(state)).next;
    state = reduceEvidenceCommand(
            state,
            DurableEvidenceCommand.pause(
                sessionId: state.session.id,
                expectedRevision: state.session.revision))
        .next;
    expect(state.session.status, LearningSessionStatus.paused);
    expect(() => reduceEvidenceCommand(state, answer(state, true)),
        throwsA(isA<EvidenceConflict>()));
    state = reduceEvidenceCommand(
            state,
            DurableEvidenceCommand.interrupt(
                sessionId: state.session.id,
                expectedRevision: state.session.revision))
        .next;
    expect(state.session.status, LearningSessionStatus.interrupted);
    state = DurableEvidenceSession.fromJson(state.toJson());
    state = reduceEvidenceCommand(
            state,
            DurableEvidenceCommand.resume(
                sessionId: state.session.id,
                expectedRevision: state.session.revision))
        .next;
    expect(state.session.learnerId, 'learnerA');
    expect(state.issue.ticket.learnerGeneration, 1);
    expect(state.prompt!.hintUsed, isTrue);
    expect(
        reduceEvidenceCommand(state, answer(state, true))
            .attempt!
            .result
            .assistance,
        AssistanceLevel.hint);
  });

  test('completion is derived, replayable and terminal without double outcomes',
      () {
    var state = fresh();
    expect(() => reduceEvidenceCommand(state, finish(state)),
        throwsA(isA<EvidenceConflict>()));
    state = reduceEvidenceCommand(state, begin(state)).next;
    state = reduceEvidenceCommand(state, answer(state, false)).next;
    state = reduceEvidenceCommand(state, answer(state, true)).next;
    final command = finish(state);
    final ended = reduceEvidenceCommand(state, command);
    expect(ended.next.session.status, LearningSessionStatus.completed);
    expect(ended.completion!.attemptCount, 2);
    expect(ended.completion!.incorrectCount, 1);
    expect(ended.completion!.assistedCorrectCount, 1);
    expect(ended.completion!.independentCorrectCount, 0);
    final replay = reduceEvidenceCommand(ended.next, command);
    expect(replay.replayed, isTrue);
    expect(replay.completion!.toJson(), ended.completion!.toJson());
    expect(() => reduceEvidenceCommand(ended.next, answer(ended.next, true)),
        throwsA(isA<EvidenceConflict>()));
    expect(DurableEvidenceSession.fromJson(ended.next.toJson()).toJson(),
        ended.next.toJson());
  });

  test(
      'abandonment retains observed wrong evidence but never fabricates completion',
      () {
    var state = fresh();
    state = reduceEvidenceCommand(state, begin(state)).next;
    state = reduceEvidenceCommand(state, answer(state, false)).next;
    final ended = reduceEvidenceCommand(
        state,
        DurableEvidenceCommand.abandon(
            sessionId: state.session.id,
            expectedRevision: state.session.revision));
    expect(ended.next.session.status, LearningSessionStatus.abandoned);
    expect(ended.next.attempts.single.result.correct, isFalse);
    expect(ended.completion, isNull);
    expect(() => reduceEvidenceCommand(ended.next, finish(ended.next)),
        throwsA(isA<EvidenceConflict>()));
    expect(DurableEvidenceSession.fromJson(ended.next.toJson()).toJson(),
        ended.next.toJson());
  });

  test(
      'strict envelope decoding rejects forged bindings, support, receipts and outcomes',
      () {
    var state = fresh();
    state = reduceEvidenceCommand(state, begin(state)).next;
    state = reduceEvidenceCommand(state, answer(state, true)).next;
    final mutations = <void Function(Map<String, Object?>)>[
      (json) => (json['session'] as Map)['learnerId'] = 'learnerB',
      (json) => (json['session'] as Map)['revision'] = 0,
      (json) => (json['prompt'] as Map)['hintUsed'] = true,
      (json) => (json['prompt'] as Map)['attemptCount'] = 7,
      (json) =>
          ((json['attempts'] as List).single as Map)['learnerId'] = 'learnerB',
      (json) => (((json['attempts'] as List).single as Map)['result']
          as Map)['assistance'] = 'hint',
      (json) => (json['receipts'] as Map)
          .remove((json['receipts'] as Map).keys.first),
      (json) => (json['receipts'] as Map)['forged'] =
          (json['receipts'] as Map).values.first,
      (json) => json['completion'] = {'schemaVersion': '1'},
    ];
    for (final mutate in mutations) {
      final record = deep(state.toJson());
      mutate(record);
      expect(
          () => DurableEvidenceSession.fromJson(record), throwsFormatException);
    }
    expect(() => state.attempts.clear(), throwsUnsupportedError);
    expect(() => state.receipts.clear(), throwsUnsupportedError);
  });

  test(
      'receipt map order is immaterial and timestamps never determine assessment order',
      () {
    var state = fresh();
    state = reduceEvidenceCommand(state, begin(state)).next;
    state = reduceEvidenceCommand(
            state,
            answer(state, false,
                occurredAt: instant.add(const Duration(minutes: 1))))
        .next;
    state = reduceEvidenceCommand(
            state,
            answer(state, true,
                occurredAt: instant.subtract(const Duration(minutes: 1))))
        .next;
    expect(state.attempts.map((attempt) => attempt.sequence), [1, 2]);
    expect(state.attempts.last.result.independentlyCorrect, isFalse);
    final record = state.toJson();
    record['receipts'] = {
      for (final entry in (record['receipts'] as Map).entries.toList().reversed)
        entry.key: entry.value
    };
    expect(DurableEvidenceSession.fromJson(record).toJson(), state.toJson());
  });

  test(
      'only fresh personalized practice outcomes route the existing mastery projection',
      () {
    for (final kind in [
      LearningActivityKind.personalizedPractice,
      LearningActivityKind.detective,
      LearningActivityKind.familyTrain,
      LearningActivityKind.wordBuilder
    ]) {
      var state = fresh(kind: kind);
      state = reduceEvidenceCommand(state, begin(state)).next;
      final command = answer(state, true);
      final result = reduceEvidenceCommand(state, command);
      expect(result.legacyMasteryGlyph,
          kind == LearningActivityKind.personalizedPractice ? 'ሀ' : isNull);
      expect(result.projectsLegacyMastery,
          kind == LearningActivityKind.personalizedPractice);
      expect(reduceEvidenceCommand(result.next, command).legacyMasteryGlyph,
          isNull);
    }
  });

  test(
      'summaries partition actual outcomes and completion without replay inflation',
      () {
    var state = fresh();
    var summary = LearnerEvidenceSummary(learnerId: 'learnerA');
    var result = reduceEvidenceCommand(state, begin(state));
    expect(summary.record(result), same(summary));
    state = result.next;
    result = reduceEvidenceCommand(state, answer(state, false));
    summary = summary.record(result);
    state = result.next;
    final command = answer(state, true);
    result = reduceEvidenceCommand(state, command);
    summary = summary.record(result);
    state = result.next;
    expect(
        summary.record(reduceEvidenceCommand(state, command)), same(summary));
    result = reduceEvidenceCommand(state, finish(state));
    summary = summary.record(result);
    final matching =
        summary.activities[LearningActivityKind.personalizedPractice]!;
    expect(matching.attempts, 2);
    expect(matching.incorrect, 1);
    expect(matching.assistedCorrect, 1);
    expect(matching.independentCorrect, 0);
    expect(matching.completedSessions, 1);
    expect(LearnerEvidenceSummary.fromJson(summary.toJson()).toJson(),
        summary.toJson());
    expect(() => summary.activities.clear(), throwsUnsupportedError);
    expect(() => LearnerEvidenceSummary(learnerId: 'learnerB').record(result),
        throwsA(isA<EvidenceConflict>()));
    expect(
        () => LearnerEvidenceSummary(
            learnerId: 'learnerA', activities: [matching, matching]),
        throwsFormatException);
    expect(
        () => LearnerEvidenceSummary(
            learnerId: 'learnerB', activities: [matching]),
        throwsFormatException);
  });

  test(
      'activity summaries remain separate and pruning details cannot rewrite totals',
      () {
    var summary = LearnerEvidenceSummary(learnerId: 'learnerA');
    for (final kind in [
      LearningActivityKind.detective,
      LearningActivityKind.wordBuilder,
      LearningActivityKind.familyTrain,
      LearningActivityKind.personalizedPractice
    ]) {
      var state = fresh(kind: kind);
      state = reduceEvidenceCommand(state, begin(state)).next;
      summary =
          summary.record(reduceEvidenceCommand(state, answer(state, true)));
      expect(() => state.requireLive(state.expiresAt),
          throwsA(isA<EvidenceExpired>()));
    }
    expect(summary.activities, hasLength(4));
    expect(
        summary.activities.values.every(
            (entry) => entry.attempts == 1 && entry.independentCorrect == 1),
        isTrue);
    final restored = LearnerEvidenceSummary.fromJson(summary.toJson());
    expect(restored.toJson(), summary.toJson());
    expect(restored.activities.containsKey(LearningActivityKind.exploration),
        isFalse);
    expect(
        () => EvidenceActivitySummary(
            learnerId: 'learnerA',
            activity: issue().activity,
            attempts: 1,
            incorrect: 0),
        throwsFormatException);
    expect(
        () => EvidenceActivitySummary(
            learnerId: 'learnerA',
            activity: issue().activity,
            completedSessions: 1),
        throwsFormatException);
  });
}
