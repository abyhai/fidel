import 'dart:convert';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/learning_archive.dart';
import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/evidence_commit_contract.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence_repository.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter_test/flutter_test.dart';

import 'learning_repository_contract.dart';
import 'package:fidel_kids/core/progress/skill_mastery.dart';
import 'package:fidel_kids/core/progress/adventure_progress.dart';

final class EvidenceTestClock {
  DateTime now = DateTime.utc(2026, 1, 1, 12);
  DateTime call() => now;
}

const evidenceTestGlyph = CurriculumItemReference(
    curriculumVersion: 'fidel-core-1',
    kind: CurriculumItemKind.glyph,
    itemId: 'fidel.glyph.u1200');

/// Identical behavioral assertions against actual SQLite and IndexedDB stores.
void registerDurableEvidenceRepositoryContract({
  required String backend,
  required Future<LearningRepositoryFixture> Function(EvidenceTestClock)
      createFixture,
  ContractTestRegistrar? testRegistrar,
}) {
  final ContractTestRegistrar testCase = testRegistrar ??
      (description, body, {skip}) => test(description, body, skip: skip);
  group('$backend durable evidence', () {
    late LearningRepositoryFixture fixture;
    late EvidenceTestClock clock;
    const practice =
        LearningActivity(LearningActivityKind.personalizedPractice);
    const detective = LearningActivity(LearningActivityKind.detective);
    final a = ChildProfile(id: 'evidenceA', ageBand: AgeBand.preschool);
    final b = ChildProfile(id: 'evidenceB', ageBand: AgeBand.toddler);
    LearningEvidenceRepository evidence() =>
        fixture.repository as LearningEvidenceRepository;

    Future<DurableEvidenceSession> start(
        {LearningActivity activity = practice, int count = 1}) async {
      final ticket = await evidence().prepareEvidenceSession(a.id);
      return evidence().issueEvidenceSession(SessionIssueCommand(
          ticket: ticket,
          activity: activity,
          curriculumVersion: 'fidel-core-1',
          plannedItemCount: count));
    }

    Future<DurableEvidenceSession> prompt(
            DurableEvidenceSession session) async =>
        (await evidence().applyEvidenceCommand(
                DurableEvidenceCommand.beginPrompt(
                    sessionId: session.session.id,
                    expectedRevision: session.session.revision,
                    promptId: 'prompt1',
                    item: evidenceTestGlyph)))
            .next;

    DurableEvidenceCommand answer(
            DurableEvidenceSession session, bool correct) =>
        DurableEvidenceCommand.attempt(
            sessionId: session.session.id,
            expectedRevision: session.session.revision,
            correct: correct,
            occurredAt: clock.now);

    setUp(() async {
      clock = EvidenceTestClock();
      fixture = await createFixture(clock);
      await fixture.repository.replaceAll([a, b]);
    });
    tearDown(() async => fixture.dispose());

    testCase(
        'summary restore is isolated, restart-safe and rejects old same-ID tickets',
        () async {
      var session = await prompt(await start());
      await evidence().applyEvidenceCommand(answer(session, true));
      expect(
          (await (fixture.repository as LearningArchiveRepository)
                  .retainedSessions(a.id))
              .single
              .attempts
              .length,
          1);
      expect(
          await (fixture.repository as LearningArchiveRepository)
              .retainedSessions(b.id),
          isEmpty);
      final ticket = await evidence().prepareEvidenceSession(a.id);
      final store = fixture.repository as LearningArchiveRepository;
      final archive = await store.exportArchive();
      final before = archive.encode();
      expect(before, isNot(contains('learning_sessions')));
      expect(before, isNot(contains('entitlement')));
      await fixture.repository.recordAttempt(b.id, 'ሀ',
          correctAnswer: false, assisted: false, now: clock.now);
      await store.restoreArchive(archive);
      expect(await store.retainedSessions(a.id), isEmpty);
      expect((await fixture.repository.loadMastery(b.id, 'ሀ')).attempts, 0);
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).correct, 1);
      await expectLater(evidence().loadEvidenceSession(session.session.id),
          throwsA(isA<EvidenceExpired>()));
      await expectLater(
          evidence().issueEvidenceSession(SessionIssueCommand(
              ticket: ticket,
              activity: practice,
              curriculumVersion: 'fidel-core-1',
              plannedItemCount: 1)),
          throwsA(isA<EvidenceConflict>()));
      await fixture.reopen();
      expect(
          (await (fixture.repository as LearningArchiveRepository)
                  .exportArchive())
              .encode(),
          before);
      final fresh = await evidence().prepareEvidenceSession(a.id);
      expect(fresh.learnerGeneration, greaterThan(ticket.learnerGeneration));
    });

    testCase(
        'invalid backup version, references, unknown fields and oversized input cannot alter storage',
        () async {
      await fixture.repository.recordAttempt(a.id, 'ሀ',
          correctAnswer: true, assisted: false, now: clock.now);
      final store = fixture.repository as LearningArchiveRepository;
      final before = (await store.exportArchive()).encode();
      final raw = jsonDecode(before) as Map<String, dynamic>;
      for (final invalid in [
        {...raw, 'version': '99'},
        {...raw, 'entitlement': true},
        {
          ...raw,
          'profiles': [
            ...(raw['profiles'] as List),
            (raw['profiles'] as List).first
          ]
        },
        {
          ...raw,
          'preferences': {
            ...(raw['preferences'] as Map),
            'activeProfileId': 'missing'
          }
        },
      ]) {
        expect(() => LearningArchive.decode(jsonEncode(invalid)),
            throwsFormatException);
      }
      expect(
          () =>
              LearningArchive.decode(' ' * (LearningArchive.maximumBytes + 1)),
          throwsFormatException);
      expect((await store.exportArchive()).encode(), before);
    });

    testCase(
        'empty backup restores safely and does not retain removed learner evidence',
        () async {
      final archive = LearningArchive.create(
          JourneySnapshot(
              profiles: [],
              preferences: const AppPreferences(),
              learnerPreferences: {}),
          {},
          {});
      await (fixture.repository as LearningArchiveRepository)
          .restoreArchive(archive);
      expect(await fixture.repository.load(), isEmpty);
      expect((await fixture.repository.loadJourney()).preferences.setupComplete,
          isFalse);
      await expectLater(evidence().evidenceSummary(a.id),
          throwsA(isA<EvidenceLearnerMissing>()));
    });

    testCase(
        'adventure rewards survive lost replies, restart, expiry and profile deletion',
        () async {
      var session = await prompt(await start());
      session =
          (await evidence().applyEvidenceCommand(answer(session, true))).next;
      expect((await evidence().evidenceSummary(a.id)).adventure.completed,
          isEmpty);
      final finish = DurableEvidenceCommand.finish(
          sessionId: session.session.id,
          expectedRevision: session.session.revision,
          completedAt: clock.now);
      await evidence().applyEvidenceCommand(finish);
      await fixture.reopen();
      await evidence().applyEvidenceCommand(finish);
      var summary = await evidence().evidenceSummary(a.id);
      expect(summary.activities[practice.kind]!.completedSessions, 1);
      expect(summary.adventure.count(practice.kind, clock.now), 1);
      expect((await evidence().evidenceSummary(b.id)).adventure.completed,
          isEmpty);
      clock.now = clock.now.add(const Duration(days: 91));
      await fixture.reopen();
      await expectLater(evidence().applyEvidenceCommand(finish),
          throwsA(isA<EvidenceExpired>()));
      summary = await evidence().evidenceSummary(a.id);
      expect(summary.activities[practice.kind]!.completedSessions, 1);
      expect(summary.adventure.count(practice.kind, clock.now), 0);
      expect(summary.adventure.completed, isEmpty);
      expect(
          AdventureRewards({
            practice.kind: summary.activities[practice.kind]!.completedSessions
          }).collectibles,
          ['highland-leaf']);
      await fixture.repository.replaceAll([b]);
      await fixture.repository.replaceAll([a, b]);
      summary = await evidence().evidenceSummary(a.id);
      expect(summary.activities, isEmpty);
      expect(summary.adventure.completed, isEmpty);
    });

    testCase(
        'a genuinely replayed activity earns a new star; a new day resets only daily goals',
        () async {
      for (var i = 0; i < 3; i++) {
        if (i == 2) clock.now = clock.now.add(const Duration(days: 1));
        var session = await prompt(await start());
        session =
            (await evidence().applyEvidenceCommand(answer(session, true))).next;
        await evidence().applyEvidenceCommand(DurableEvidenceCommand.finish(
            sessionId: session.session.id,
            expectedRevision: session.session.revision,
            completedAt: clock.now));
      }
      final summary = await evidence().evidenceSummary(a.id);
      expect(summary.activities[practice.kind]!.completedSessions, 3);
      expect(summary.adventure.count(practice.kind, clock.now), 1);
      expect(AdventureRewards({practice.kind: 3}).collectibles.length, 2);
    });

    testCase(
        'retained target progress commits once, isolates learners and survives pruning',
        () async {
      var session = await prompt(await start());
      final command = answer(session, true);
      await evidence().applyEvidenceCommand(command);
      await evidence().applyEvidenceCommand(command);
      await fixture.reopen();
      var rows = (await evidence().evidenceSummary(a.id)).progress;
      expect(rows.values.single.state.independentCorrect, 1);
      expect(rows.values.single.state.reviewStage, 1);
      expect((await evidence().evidenceSummary(b.id)).progress, isEmpty);
      clock.now = clock.now.add(const Duration(days: 91));
      await evidence().pruneEvidence();
      await fixture.reopen();
      rows = (await evidence().evidenceSummary(a.id)).progress;
      expect(rows.values.single.state.attempts, 1);
      expect(rows.values.single.state.reviewStage, 1);
      await expectLater(evidence().applyEvidenceCommand(command),
          throwsA(isA<EvidenceExpired>()));
      session = await prompt(await start());
      await evidence().applyEvidenceCommand(answer(session, true));
      expect(
          (await evidence().evidenceSummary(a.id))
              .progress
              .values
              .single
              .state
              .reviewStage,
          2);
    });

    testCase(
        'retained spacing requires due different sessions and preserves recovery history',
        () async {
      for (final day in [0, 1, 4]) {
        clock.now = DateTime.utc(2026, 1, 1, 12).add(Duration(days: day));
        final session = await prompt(await start(activity: detective));
        await evidence().applyEvidenceCommand(answer(session, true));
        await fixture.reopen();
      }
      var state =
          (await evidence().evidenceSummary(a.id)).progress.values.single.state;
      expect(state.confidence, SkillConfidence.spacedEvidence);
      clock.now = clock.now.add(const Duration(days: 1));
      var session = await prompt(await start());
      session =
          (await evidence().applyEvidenceCommand(answer(session, false))).next;
      await evidence().applyEvidenceCommand(answer(session, true));
      state =
          (await evidence().evidenceSummary(a.id)).progress.values.single.state;
      expect(state.independentCorrect, 3);
      expect(state.incorrect, 1);
      expect(state.assistedCorrect, 1);
      expect(state.reviewStage, 0);
      expect(state.dueAt, clock.now.add(const Duration(minutes: 10)));
      await fixture.repository.replaceAll([b]);
      await fixture.repository.replaceAll([a, b]);
      expect((await evidence().evidenceSummary(a.id)).progress, isEmpty);
    });

    testCase('retained hints and sequencing cannot inflate matching confidence',
        () async {
      var session = await prompt(await start(
          activity: const LearningActivity(LearningActivityKind.familyTrain)));
      session = (await evidence().applyEvidenceCommand(
              DurableEvidenceCommand.hint(
                  sessionId: session.session.id,
                  expectedRevision: session.session.revision)))
          .next;
      await evidence().applyEvidenceCommand(answer(session, true));
      final summary = await evidence().evidenceSummary(a.id);
      expect(summary.progress.keys.single.skill,
          LearningSkill.familyOrderSequencing);
      expect(summary.progress.values.single.state.independentCorrect, 0);
      expect(summary.progress.values.single.state.assistedCorrect, 1);
      expect(summary.progress.values.single.state.reviewStage, 0);
    });

    testCase('migration does not manufacture sessions or summary outcomes',
        () async {
      final summary = await evidence().evidenceSummary(a.id);
      expect(summary.activities, isEmpty);
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).attempts, 0);
    });

    testCase('reservation, activation and exact issuance replay survive reopen',
        () async {
      final ticket = await evidence().prepareEvidenceSession(a.id);
      final command = SessionIssueCommand(
          ticket: ticket,
          activity: practice,
          curriculumVersion: 'fidel-core-1',
          plannedItemCount: 1);
      await fixture.reopen();
      final session = await evidence().issueEvidenceSession(command);
      final replay = await evidence().issueEvidenceSession(command);
      expect(replay.toJson(), session.toJson());
      expect(session.session.revision, 0);
      expect(session.session.startedAt, clock.now);
      expect(session.expiresAt, clock.now.add(const Duration(days: 90)));
    });

    testCase(
        'wrong and assisted retry commit once with matching projection parity',
        () async {
      var session = await prompt(await start());
      final wrong = answer(session, false);
      final first = await evidence().applyEvidenceCommand(wrong);
      expect(first.attempt!.result.assistance, AssistanceLevel.none);
      session = first.next;
      final correct = answer(session, true);
      final second = await evidence().applyEvidenceCommand(correct);
      expect(second.attempt!.result.assistance, AssistanceLevel.retry);
      await fixture.reopen();
      expect((await evidence().applyEvidenceCommand(wrong)).replayed, isTrue);
      expect((await evidence().applyEvidenceCommand(correct)).replayed, isTrue);
      final mastery = await fixture.repository.loadMastery(a.id, 'ሀ');
      expect([mastery.attempts, mastery.correct, mastery.streak], [2, 1, 0]);
      final summary =
          (await evidence().evidenceSummary(a.id)).activities[practice.kind]!;
      expect([
        summary.attempts,
        summary.incorrect,
        summary.independentCorrect,
        summary.assistedCorrect
      ], [
        2,
        1,
        0,
        1
      ]);
      expect((await fixture.repository.loadMastery(b.id, 'ሀ')).attempts, 0);
    });

    testCase(
        'hints are sticky and stale alternate commands cannot erase support',
        () async {
      var session = await prompt(await start());
      final staleAnswer = answer(session, true);
      final hint = DurableEvidenceCommand.hint(
          sessionId: session.session.id,
          expectedRevision: session.session.revision);
      session = (await evidence().applyEvidenceCommand(hint)).next;
      expect((await evidence().applyEvidenceCommand(hint)).replayed, isTrue);
      await expectLater(evidence().applyEvidenceCommand(staleAnswer),
          throwsA(isA<EvidenceConflict>()));
      final result =
          await evidence().applyEvidenceCommand(answer(session, true));
      expect(result.attempt!.result.assistance, AssistanceLevel.hint);
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).streak, 0);
    });

    testCase(
        'conflicting replay and stale revision preserve committed evidence',
        () async {
      final session = await prompt(await start());
      final command = answer(session, true);
      final saved = await evidence().applyEvidenceCommand(command);
      await expectLater(evidence().applyEvidenceCommand(answer(session, false)),
          throwsA(isA<EvidenceConflict>()));
      expect(
          (await evidence().loadEvidenceSession(session.session.id)).toJson(),
          saved.next.toJson());
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).attempts, 1);
    });

    testCase(
        'other observed skills never alter the existing practice projection',
        () async {
      for (final activity in [
        detective,
        const LearningActivity(LearningActivityKind.familyTrain),
        const LearningActivity(LearningActivityKind.wordBuilder)
      ]) {
        final session = await prompt(await start(activity: activity));
        await evidence().applyEvidenceCommand(answer(session, true));
      }
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).attempts, 0);
      final summary = await evidence().evidenceSummary(a.id);
      expect(summary.activities.length, 3);
      expect(summary.activities.values.map((row) => row.independentCorrect),
          everyElement(1));
    });

    testCase(
        'pause, interruption and active learner switch never rebind a session',
        () async {
      var session = await prompt(await start());
      session = (await evidence().applyEvidenceCommand(
              DurableEvidenceCommand.pause(
                  sessionId: session.session.id,
                  expectedRevision: session.session.revision)))
          .next;
      await fixture.repository.selectActiveProfile(b.id);
      await expectLater(evidence().applyEvidenceCommand(answer(session, true)),
          throwsStateError);
      session = (await evidence().applyEvidenceCommand(
              DurableEvidenceCommand.resume(
                  sessionId: session.session.id,
                  expectedRevision: session.session.revision)))
          .next;
      session = (await evidence().applyEvidenceCommand(
              DurableEvidenceCommand.interrupt(
                  sessionId: session.session.id,
                  expectedRevision: session.session.revision)))
          .next;
      await fixture.reopen();
      session = (await evidence().applyEvidenceCommand(
              DurableEvidenceCommand.resume(
                  sessionId: session.session.id,
                  expectedRevision: session.session.revision)))
          .next;
      await evidence().applyEvidenceCommand(answer(session, true));
      expect((await fixture.repository.loadJourney()).activeProfile!.id, b.id);
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).attempts, 1);
      expect((await fixture.repository.loadMastery(b.id, 'ሀ')).attempts, 0);
    });

    testCase(
        'completion counts are derived and exact terminal replay is idempotent',
        () async {
      var session = await prompt(await start());
      await expectLater(
          evidence().applyEvidenceCommand(DurableEvidenceCommand.finish(
              sessionId: session.session.id,
              expectedRevision: session.session.revision,
              completedAt: clock.now)),
          throwsStateError);
      session =
          (await evidence().applyEvidenceCommand(answer(session, true))).next;
      final finish = DurableEvidenceCommand.finish(
          sessionId: session.session.id,
          expectedRevision: session.session.revision,
          completedAt: clock.now);
      final result = await evidence().applyEvidenceCommand(finish);
      expect(result.completion!.independentCorrectCount, 1);
      expect((await evidence().applyEvidenceCommand(finish)).replayed, isTrue);
      expect(
          (await evidence().evidenceSummary(a.id))
              .activities[practice.kind]!
              .completedSessions,
          1);
      await expectLater(
          evidence().applyEvidenceCommand(answer(result.next, true)),
          throwsStateError);
    });

    testCase(
        'deletion cascades evidence and summaries and readd changes incarnation',
        () async {
      final oldTicket = await evidence().prepareEvidenceSession(a.id);
      final session = await prompt(await start());
      await evidence().applyEvidenceCommand(answer(session, true));
      await fixture.repository.replaceAll([b]);
      await fixture.repository.replaceAll([a, b]);
      final newTicket = await evidence().prepareEvidenceSession(a.id);
      expect(newTicket.learnerGeneration, isNot(oldTicket.learnerGeneration));
      expect(newTicket.nextOrdinal, greaterThan(oldTicket.nextOrdinal));
      expect((await evidence().evidenceSummary(a.id)).activities, isEmpty);
      await expectLater(evidence().loadEvidenceSession(session.session.id),
          throwsA(isA<EvidenceExpired>()));
      await expectLater(
          evidence().issueEvidenceSession(SessionIssueCommand(
              ticket: oldTicket,
              activity: practice,
              curriculumVersion: 'fidel-core-1',
              plannedItemCount: 1)),
          throwsStateError);
    });

    testCase(
        'expiry is absolute at ninety days and retains cumulative summaries only',
        () async {
      var session = await prompt(await start());
      final command = answer(session, true);
      session = (await evidence().applyEvidenceCommand(command)).next;
      clock.now = session.expiresAt.subtract(const Duration(milliseconds: 1));
      expect((await evidence().applyEvidenceCommand(command)).replayed, isTrue);
      clock.now = session.expiresAt;
      await expectLater(evidence().loadEvidenceSession(session.session.id),
          throwsA(isA<EvidenceExpired>()));
      await expectLater(evidence().applyEvidenceCommand(command),
          throwsA(isA<EvidenceExpired>()));
      expect(
          (await evidence().evidenceSummary(a.id))
              .activities[practice.kind]!
              .attempts,
          1);
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).attempts, 1);
      clock.now = DateTime.utc(2026, 1, 1);
      await fixture.reopen();
      await expectLater(evidence().loadEvidenceSession(session.session.id),
          throwsA(isA<EvidenceExpired>()));
    });

    testCase(
        'expired unactivated reservation and forged unknown tickets cannot issue',
        () async {
      final ticket = await evidence().prepareEvidenceSession(a.id);
      clock.now = clock.now.add(const Duration(days: 90));
      await fixture.reopen();
      await expectLater(
          evidence().issueEvidenceSession(SessionIssueCommand(
              ticket: ticket,
              activity: practice,
              curriculumVersion: 'fidel-core-1',
              plannedItemCount: 1)),
          throwsA(isA<EvidenceExpired>()));
      final fresh = await evidence().prepareEvidenceSession(a.id);
      final forged = SessionIssueTicket(
          databaseNonce: fresh.databaseNonce,
          nextOrdinal: fresh.nextOrdinal + 1,
          learnerId: a.id,
          learnerGeneration: fresh.learnerGeneration);
      await expectLater(
          evidence().issueEvidenceSession(SessionIssueCommand(
              ticket: forged,
              activity: practice,
              curriculumVersion: 'fidel-core-1',
              plannedItemCount: 1)),
          throwsA(isA<EvidenceExpired>()));
    });

    testCase(
        'legacy aggregates survive new outcomes and detail pruning without double count',
        () async {
      await fixture.repository.recordAttempt(a.id, 'ሀ',
          correctAnswer: true, assisted: false, now: clock.now);
      final session = await prompt(await start());
      final command = answer(session, true);
      await evidence().applyEvidenceCommand(command);
      await evidence().applyEvidenceCommand(command);
      clock.now = clock.now.add(const Duration(days: 91));
      await evidence().pruneEvidence();
      expect((await fixture.repository.loadMastery(a.id, 'ሀ')).attempts, 2);
      expect(
          (await evidence().evidenceSummary(a.id))
              .activities[practice.kind]!
              .attempts,
          1);
    });
  });
}
