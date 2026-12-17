import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';
import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/games/framework/game_round.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/games/matching_game.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/reading/vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';

const _matching = LearningActivity(LearningActivityKind.detective);
final _started = DateTime.utc(2026, 12, 17);

MatchingGameRound _round(
        {int length = 2, int seed = 42, DateTime Function()? clock}) =>
    MatchingGameRound(
        activity: _matching,
        configuration:
            MatchingConfiguration(ageBand: AgeBand.preschool, length: length),
        random: SeededGameRandom(seed),
        clock: clock ?? () => _started);

// Pure reducer fixtures exercise receipt shape, never pretend a database wrote.
DurableEvidenceSession _issued(GameRound round,
        {String learnerId = 'child_a', int ordinal = 1, DateTime? start}) =>
    createEvidenceSession(
        SessionIssueCommand(
            ticket: SessionIssueTicket(
                databaseNonce: List.filled(32, 'a').join(),
                nextOrdinal: ordinal,
                learnerId: learnerId,
                learnerGeneration: 1),
            activity: round.activity,
            curriculumVersion: VersionedFidelCatalog.currentVersion,
            plannedItemCount: round.plannedItemCount),
        start ?? _started);

DurableEvidenceSession _begin(
    DurableEvidenceSession current, GamePrompt prompt) {
  if (current.prompt?.id == prompt.id) {
    return current;
  }
  return reduceEvidenceCommand(
          current,
          DurableEvidenceCommand.beginPrompt(
              sessionId: current.session.id,
              expectedRevision: current.session.revision,
              promptId: prompt.id,
              item: prompt.target))
      .next;
}

DurableEvidenceSession _submit(
    DurableEvidenceSession current, GamePrompt prompt, bool correct,
    {bool finish = true}) {
  var next = _begin(current, prompt);
  next = reduceEvidenceCommand(
          next,
          DurableEvidenceCommand.attempt(
              sessionId: next.session.id,
              expectedRevision: next.session.revision,
              correct: correct,
              occurredAt: next.session.startedAt
                  .add(Duration(seconds: next.session.revision))))
      .next;
  if (finish &&
      correct &&
      next.completedItemCount == next.session.plannedItemCount) {
    next = reduceEvidenceCommand(
            next,
            DurableEvidenceCommand.finish(
                sessionId: next.session.id,
                expectedRevision: next.session.revision,
                completedAt: next.session.startedAt
                    .add(Duration(seconds: next.session.revision))))
        .next;
  }
  return DurableEvidenceSession.fromJson(next.toJson());
}

DurableEvidenceSession _hint(
    DurableEvidenceSession current, GamePrompt prompt) {
  final next = _begin(current, prompt);
  return reduceEvidenceCommand(
          next,
          DurableEvidenceCommand.hint(
              sessionId: next.session.id,
              expectedRevision: next.session.revision))
      .next;
}

DurableEvidenceSession _lifecycle(
    DurableEvidenceSession current, DurableEvidenceCommandKind kind) {
  final command = switch (kind) {
    DurableEvidenceCommandKind.pause => DurableEvidenceCommand.pause(
        sessionId: current.session.id,
        expectedRevision: current.session.revision),
    DurableEvidenceCommandKind.interrupt => DurableEvidenceCommand.interrupt(
        sessionId: current.session.id,
        expectedRevision: current.session.revision),
    DurableEvidenceCommandKind.resume => DurableEvidenceCommand.resume(
        sessionId: current.session.id,
        expectedRevision: current.session.revision),
    DurableEvidenceCommandKind.abandon => DurableEvidenceCommand.abandon(
        sessionId: current.session.id,
        expectedRevision: current.session.revision),
    _ =>
      throw ArgumentError.value(kind, 'kind', 'Expected a lifecycle command'),
  };
  return DurableEvidenceSession.fromJson(
      reduceEvidenceCommand(current, command).next.toJson());
}

GameAnswerEvaluation _correct(GameRound round) {
  final prompt = round.currentPrompt!;
  final choice = prompt.choices.firstWhere(
      (choice) => choice.enabled && choice.glyph == prompt.targetGlyph);
  return round.evaluate(choice.id, prompt: prompt)!;
}

void main() {
  test('matching adapter retains existing generator and next-question behavior',
      () {
    final round = _round(length: 5);
    final legacy = MatchingSession(random: SeededGameRandom(42));
    var committed = _issued(round);
    round.bind(committed);
    for (var index = 0; index < 5; index++) {
      final prompt = round.currentPrompt!;
      expect(prompt.targetGlyph, legacy.question.target);
      expect(prompt.choices.map((choice) => choice.glyph),
          legacy.question.choices);
      final evaluated = _correct(round);
      committed = _submit(committed, prompt, true);
      round.acknowledgeAnswer(evaluated, committed: committed);
      legacy.answer(legacy.question.target);
      expect(round.completedItemCount, legacy.completed);
      expect(round.independentCorrect, legacy.independentCorrect);
      expect(round.finished, legacy.finished);
      if (!round.finished) {
        expect(round.advance(), isTrue);
        legacy.next();
      }
    }
    expect(round.completion!.independentCorrectCount, 5);
    expect(round.currentPrompt, isNull);
  });

  test('evaluation is pure and invalid controls create no assessed outcome',
      () {
    final round = _round();
    final committed = _issued(round);
    round.bind(committed);
    final prompt = round.currentPrompt!;
    expect(round.evaluate('absent', prompt: prompt), isNull);
    for (final choice in prompt.choices) {
      final result = round.evaluate(choice.id, prompt: prompt)!;
      expect(result.correct, choice.glyph == prompt.targetGlyph);
      expect(round.currentPrompt, same(prompt));
      expect(round.completedItemCount, 0);
      expect(round.session!.revision, 0);
    }
    expect(round.advance(), isFalse);
    expect(round.completion, isNull);
  });

  test(
      'wrong receipt latches support, invalidates callbacks and cannot advance',
      () {
    final round = _round(length: 1);
    var committed = _issued(round);
    round.bind(committed);
    final original = round.currentPrompt!;
    final wrong = round.evaluate(
        original.choices.firstWhere((c) => c.glyph != original.targetGlyph).id,
        prompt: original)!;
    final futureWrong = _submit(committed, original, false);
    expect(round.currentPrompt, same(original));
    expect(round.completedItemCount, 0);
    round.acknowledgeAnswer(wrong, committed: futureWrong);
    committed = futureWrong;
    expect(round.completedItemCount, 0);
    expect(round.advance(), isFalse);
    expect(round.evaluate(original.choices.first.id, prompt: original), isNull);
    expect(() => round.acknowledgeAnswer(wrong, committed: futureWrong),
        throwsStateError);
    final correct = _correct(round);
    committed = _submit(committed, correct.prompt, true);
    round.acknowledgeAnswer(correct, committed: committed);
    expect(round.finished, isTrue);
    expect(round.independentCorrect, 0);
    expect(round.completion!.attemptCount, 2);
    expect(round.completion!.assistedCorrectCount, 1);
    expect(committed.attempts.last.result.assistance, AssistanceLevel.retry);
  });

  test('hint acknowledgement does not count an answer or apply stale support',
      () {
    final round = _round(length: 1);
    var committed = _issued(round);
    round.bind(committed);
    final before = round.currentPrompt!;
    final hinted = _hint(committed, before);
    expect(round.currentPrompt, same(before));
    round.acknowledgeHint(before, committed: hinted);
    committed = hinted;
    expect(round.completedItemCount, 0);
    expect(round.independentCorrect, 0);
    expect(() => round.acknowledgeHint(before, committed: hinted),
        throwsStateError);
    final correct = _correct(round);
    committed = _submit(committed, correct.prompt, true);
    round.acknowledgeAnswer(correct, committed: committed);
    expect(round.completion!.assistedCorrectCount, 1);
    expect(committed.attempts.single.result.assistance, AssistanceLevel.hint);
  });

  test('final visual advance waits for the final completion receipt', () {
    final round = _round(length: 1);
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    final attemptOnly = _submit(initial, correct.prompt, true, finish: false);
    expect(() => round.acknowledgeAnswer(correct, committed: attemptOnly),
        throwsStateError);
    expect(round.completedItemCount, 0);
    expect(round.currentPrompt, same(correct.prompt));
    final finished = reduceEvidenceCommand(
            attemptOnly,
            DurableEvidenceCommand.finish(
                sessionId: initial.session.id,
                expectedRevision: attemptOnly.session.revision,
                completedAt: _started.add(const Duration(seconds: 5))))
        .next;
    round.acknowledgeAnswer(correct, committed: finished);
    expect(round.finished, isTrue);
    expect(round.completion, same(finished.completion));
  });

  test('mismatched correctness leaves engine and receipt checkpoint unchanged',
      () {
    final round = _round();
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    final wrongReceipt = _submit(initial, correct.prompt, false);
    expect(() => round.acknowledgeAnswer(correct, committed: wrongReceipt),
        throwsStateError);
    expect(round.session!.revision, 0);
    expect(round.currentPrompt, same(correct.prompt));
    round.acknowledgeAnswer(correct,
        committed: _submit(initial, correct.prompt, true));
    expect(round.completedItemCount, 1);
  });

  test('different prompt or target cannot acknowledge the captured selection',
      () {
    final round = _round();
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    final differentGlyph = correct.prompt.choices
        .firstWhere((choice) => choice.glyph != correct.prompt.targetGlyph)
        .glyph;
    for (final prompt in [
      GamePrompt(
          ordinal: 2,
          target: correct.prompt.target,
          choices: correct.prompt.choices),
      GamePrompt(
          ordinal: 1,
          target: gameGlyphReference(differentGlyph),
          choices: correct.prompt.choices),
    ]) {
      expect(
          () => round.acknowledgeAnswer(correct,
              committed: _submit(initial, prompt, true)),
          throwsStateError);
      expect(round.currentPrompt, same(correct.prompt));
      expect(round.completedItemCount, 0);
    }
  });

  test('wrong followed by hint keeps both support categories until resolution',
      () {
    final round = _round(length: 1);
    var committed = _issued(round);
    round.bind(committed);
    final prompt = round.currentPrompt!;
    final wrong = round.evaluate(
        prompt.choices
            .firstWhere((choice) => choice.glyph != prompt.targetGlyph)
            .id,
        prompt: prompt)!;
    committed = _submit(committed, prompt, false);
    round.acknowledgeAnswer(wrong, committed: committed);
    final afterWrong = round.currentPrompt!;
    committed = _hint(committed, afterWrong);
    round.acknowledgeHint(afterWrong, committed: committed);
    final correct = _correct(round);
    committed = _submit(committed, correct.prompt, true);
    round.acknowledgeAnswer(correct, committed: committed);
    expect(committed.attempts.last.result.assistance,
        AssistanceLevel.hintAndRetry);
    expect(round.independentCorrect, 0);
    expect(round.completion!.assistedCorrectCount, 1);
  });

  test('other learner/session and changed issuance time cannot replace binding',
      () {
    final round = _round();
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    for (final different in [
      _issued(round, learnerId: 'child_b'),
      _issued(round, ordinal: 2),
      _issued(round, start: _started.add(const Duration(days: 1))),
    ]) {
      expect(
          () => round.acknowledgeAnswer(correct,
              committed: _submit(different, correct.prompt, true)),
          throwsStateError);
      expect(round.session!.id, initial.session.id);
      expect(round.completedItemCount, 0);
    }
  });

  test('bind requires a fresh matching session and never rebinds a round', () {
    final round = _round();
    final initial = _issued(round);
    final prompt = round.currentPrompt!;
    expect(() => round.bind(_begin(initial, prompt)), throwsStateError);
    expect(() => round.bind(_issued(_round(length: 3))), throwsStateError);
    expect(
        () => round
            .bind(_issued(FamilyTrainGameRound(random: SeededGameRandom(0)))),
        throwsStateError);
    round.bind(initial);
    expect(() => round.bind(initial), throwsStateError);
  });

  test('unrelated lifecycle commands in a receipt do not advance the engine',
      () {
    final round = _round();
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    var next = reduceEvidenceCommand(
            initial,
            DurableEvidenceCommand.pause(
                sessionId: initial.session.id, expectedRevision: 0))
        .next;
    next = reduceEvidenceCommand(
            next,
            DurableEvidenceCommand.resume(
                sessionId: initial.session.id, expectedRevision: 1))
        .next;
    next = _submit(next, correct.prompt, true);
    expect(() => round.acknowledgeAnswer(correct, committed: next),
        throwsStateError);
    expect(round.completedItemCount, 0);
  });

  test('more than one unacknowledged outcome cannot be collapsed into one tap',
      () {
    final round = _round();
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    final wrong = _submit(initial, correct.prompt, false);
    final both = _submit(wrong, correct.prompt, true);
    expect(() => round.acknowledgeAnswer(correct, committed: both),
        throwsStateError);
    expect(round.completedItemCount, 0);
    expect(round.session!.revision, 0);
  });

  test('an exact transport replay acknowledges once without duplicate scoring',
      () {
    final round = _round(length: 1);
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    final committed = _submit(initial, correct.prompt, true);
    final attempt = committed.receipts.values
        .singleWhere((c) => c.kind == DurableEvidenceCommandKind.attempt);
    final replay = reduceEvidenceCommand(committed, attempt);
    expect(replay.replayed, isTrue);
    round.acknowledgeAnswer(correct, committed: replay.next);
    expect(round.completedItemCount, 1);
    expect(round.completion!.attemptCount, 1);
    expect(() => round.acknowledgeAnswer(correct, committed: replay.next),
        throwsStateError);
    expect(round.independentCorrect, 1);
  });

  test('matching next remains explicit and invalidates the prior prompt', () {
    final round = _round();
    var committed = _issued(round);
    round.bind(committed);
    final first = _correct(round);
    committed = _submit(committed, first.prompt, true);
    round.acknowledgeAnswer(first, committed: committed);
    expect(round.awaitingAdvance, isTrue);
    expect(round.currentPrompt, isNull);
    expect(round.advance(), isTrue);
    expect(round.advance(), isFalse);
    expect(round.currentPrompt!.id, 'slot.2');
    expect(round.evaluate(first.choice.id, prompt: first.prompt), isNull);
  });

  test('train keeps seven ordered slots and previously used controls disabled',
      () {
    final round = FamilyTrainGameRound(
        random: SeededGameRandom(42), clock: () => _started);
    var committed = _issued(round);
    round.bind(committed);
    final targets = <String>[];
    final used = <String>{};
    for (var index = 0; index < 7; index++) {
      final prompt = round.currentPrompt!;
      expect(prompt.choices, hasLength(7));
      expect(
          prompt.choices
              .where((choice) => !choice.enabled)
              .map((c) => c.id)
              .toSet(),
          used);
      for (final id in used) {
        expect(round.evaluate(id, prompt: prompt), isNull);
      }
      final correct = _correct(round);
      targets.add(prompt.targetGlyph);
      used.add(correct.choice.id);
      committed = _submit(committed, prompt, true);
      round.acknowledgeAnswer(correct, committed: committed);
      expect(round.advance(), isFalse);
    }
    final family =
        resolveGameGlyph(gameGlyphReference(targets.first)).familyReference;
    final definition =
        VersionedFidelCatalog.current.resolve(family) as FidelFamilyDefinition;
    expect(targets,
        definition.glyphReferences.map((ref) => resolveGameGlyph(ref).glyph));
    expect(round.plannedItemCount, 7);
    expect(round.finished, isTrue);
    expect(round.completion!.completedItemCount, 7);
  });

  test('word copying uses per-index repeated tiles without spelling claims',
      () {
    final round = WordBuilderGameRound(
        configuration: WordBuilderConfiguration(
            const VocabularyWord('ሀሀሁ', 'Synthetic duplicate-tile test only')),
        random: SeededGameRandom(42),
        clock: () => _started);
    var committed = _issued(round);
    round.bind(committed);
    final first = round.currentPrompt!;
    expect(first.choices.map((choice) => choice.id).toSet(), hasLength(3));
    expect(first.choices.where((choice) => choice.glyph == 'ሀ'), hasLength(2));
    expect(round.supportsHint, isFalse);
    expect(
        () => round.acknowledgeHint(first, committed: _hint(committed, first)),
        throwsStateError);
    final used = <String>{};
    for (var index = 0; index < 3; index++) {
      final prompt = round.currentPrompt!;
      for (final id in used) {
        expect(round.evaluate(id, prompt: prompt), isNull);
      }
      final correct = _correct(round);
      used.add(correct.choice.id);
      committed = _submit(committed, prompt, true);
      round.acknowledgeAnswer(correct, committed: committed);
    }
    expect(used, hasLength(3));
    expect(round.finished, isTrue);
    expect(round.session!.activity.skill, LearningSkill.wordTileSequencing);
    expect(round.completion!.attemptCount, 3);
  });

  test('sequencing engines wait for wrong receipts and reset support next slot',
      () {
    for (final round in <GameRound>[
      FamilyTrainGameRound(random: SeededGameRandom(42), clock: () => _started),
      WordBuilderGameRound(
          configuration: WordBuilderConfiguration(vocabulary.first),
          random: SeededGameRandom(42),
          clock: () => _started),
    ]) {
      var committed = _issued(round);
      round.bind(committed);
      final prompt = round.currentPrompt!;
      final wrong = round.evaluate(
          prompt.choices
              .firstWhere((choice) =>
                  choice.enabled && choice.glyph != prompt.targetGlyph)
              .id,
          prompt: prompt)!;
      committed = _submit(committed, prompt, false);
      expect(round.completedItemCount, 0);
      expect(round.currentPrompt, same(prompt));
      round.acknowledgeAnswer(wrong, committed: committed);
      expect(round.completedItemCount, 0);
      expect(round.currentPrompt!.id, 'slot.1');
      while (!round.finished) {
        final correct = _correct(round);
        committed = _submit(committed, correct.prompt, true);
        round.acknowledgeAnswer(correct, committed: committed);
      }
      expect(committed.attempts[1].result.assistance, AssistanceLevel.retry);
      expect(round.completion!.assistedCorrectCount, 1);
      expect(round.completion!.independentCorrectCount,
          round.plannedItemCount - 1);
      expect(round.completion!.attemptCount, round.plannedItemCount + 1);
    }
  });

  test('prompt collections are immutable and malformed controls are rejected',
      () {
    final prompt = _round().currentPrompt!;
    expect(() => prompt.choices.clear(), throwsUnsupportedError);
    for (final choices in [
      <GameChoice>[],
      [GameChoice(id: 'only', glyph: 'ሁ')],
      [
        const GameChoice(id: 'same', glyph: 'ሀ'),
        const GameChoice(id: 'same', glyph: 'ሁ'),
      ],
      [const GameChoice(id: 'disabled', glyph: 'ሀ', enabled: false)],
      [const GameChoice(id: 'unknown', glyph: 'A')],
    ]) {
      expect(
          () => GamePrompt(
              ordinal: 1, target: gameGlyphReference('ሀ'), choices: choices),
          throwsFormatException);
    }
    expect(
        () => GamePrompt(
            ordinal: 0, target: prompt.target, choices: prompt.choices),
        throwsArgumentError);
  });

  test(
      'exact 90-day expiry clears binding, question and completion with no renewal',
      () {
    var now = _started;
    final round = _round(length: 1, clock: () => now);
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    final committed = _submit(initial, correct.prompt, true);
    round.acknowledgeAnswer(correct, committed: committed);
    expect(round.completion, isNotNull);
    now = _started
        .add(evidenceDetailRetention)
        .subtract(const Duration(milliseconds: 1));
    expect(round.session, isNotNull);
    expect(round.completedItemCount, 1);
    now = now.add(const Duration(milliseconds: 1));
    expect(round.completion,
        isNull); // Any view read checks the absolute deadline.
    expect(round.invalidated, isTrue);
    expect(round.currentPrompt, isNull);
    expect(round.session, isNull);
    expect(round.completedItemCount, 0);
    expect(round.independentCorrect, 0);
    expect(round.finished, isFalse);
    expect(round.advance(), isFalse);
    expect(round.evaluate(correct.choice.id, prompt: correct.prompt), isNull);
    expect(() => round.acknowledgeAnswer(correct, committed: committed),
        throwsStateError);
    now = _started;
    expect(
        round.session, isNull); // Moving a clock backwards cannot resurrect it.
    expect(() => round.bind(initial), throwsStateError);
  });

  test('explicit invalidation releases an unfinished round and blocks late ack',
      () {
    final round = _round();
    final initial = _issued(round);
    round.bind(initial);
    final correct = _correct(round);
    final later = _submit(initial, correct.prompt, true);
    round.invalidate();
    round.invalidate();
    expect(round.invalidated, isTrue);
    expect(round.currentPrompt, isNull);
    expect(round.session, isNull);
    expect(round.completion, isNull);
    expect(round.evaluate(correct.choice.id, prompt: correct.prompt), isNull);
    expect(() => round.acknowledgeAnswer(correct, committed: later),
        throwsStateError);
    expect(() => round.buildPrompt(), throwsStateError);
    expect(() => round.bind(initial), throwsStateError);
  });

  test('already expired session cannot bind a fresh candidate engine', () {
    final expiredNow = _started.add(evidenceDetailRetention);
    final round = _round(clock: () => expiredNow);
    expect(() => round.bind(_issued(round)), throwsA(isA<EvidenceExpired>()));
    expect(round.session, isNull);
    expect(round.completedItemCount, 0);
  });

  test('expiry during a view read clears the view without throwing', () {
    var expireDuringRead = false;
    var reads = 0;
    final round = _round(clock: () {
      if (expireDuringRead && ++reads >= 2) {
        return _started.add(evidenceDetailRetention);
      }
      return _started;
    });
    round.bind(_issued(round));
    expireDuringRead = true;
    expect(round.currentPrompt, isNull);
    expect(round.invalidated, isTrue);
    expect(round.session, isNull);
  });

  test('expiry observed at answer or hint acknowledgement stays invalidated',
      () {
    for (final hint in [false, true]) {
      var clockReads = 0;
      int? expiresOnRead;
      final round = _round(clock: () {
        clockReads++;
        return clockReads == expiresOnRead
            ? _started.add(evidenceDetailRetention)
            : _started;
      });
      final initial = _issued(round);
      round.bind(initial);
      final correct = _correct(round);
      final committed = hint
          ? _hint(initial, correct.prompt)
          : _submit(initial, correct.prompt, true);
      // Measure the public validation read, then advance only at the following
      // live-receipt check. This avoids coupling the fault to a getter count.
      clockReads = 0;
      if (hint) {
        expect(round.currentPrompt, same(correct.prompt));
      } else {
        expect(round.evaluate(correct.choice.id, prompt: correct.prompt),
            isNotNull);
      }
      expiresOnRead = clockReads + 1;
      clockReads = 0;
      expect(
          () => hint
              ? round.acknowledgeHint(correct.prompt, committed: committed)
              : round.acknowledgeAnswer(correct, committed: committed),
          throwsA(isA<EvidenceExpired>()));
      // All subsequent clock reads move back before expiry. Observation must
      // already have released the engine and original learner binding.
      expiresOnRead = null;
      expect(round.invalidated, isTrue);
      expect(round.session, isNull);
      expect(round.currentPrompt, isNull);
      expect(round.completedItemCount, 0);
      expect(() => round.bind(initial), throwsStateError);
    }
  });

  group('explicit lifecycle acknowledgements', () {
    test('active pause hides controls without recording an outcome', () {
      final round = _round();
      final initial = _issued(round);
      round.bind(initial);
      final before = round.currentPrompt!;
      final evaluated = _correct(round);
      final paused = _lifecycle(initial, DurableEvidenceCommandKind.pause);
      round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
          committed: paused);
      expect(round.session!.status, LearningSessionStatus.paused);
      expect(round.session!.revision, 1);
      expect(round.currentPrompt, isNull);
      expect(round.evaluate(evaluated.choice.id, prompt: before), isNull);
      expect(round.advance(), isFalse);
      expect(
          () =>
              round.acknowledgeHint(before, committed: _hint(initial, before)),
          throwsStateError);
      expect(round.completedItemCount, 0);
      expect(round.independentCorrect, 0);
      expect(round.completion, isNull);
      expect(paused.attempts, isEmpty);
    });

    test('paused interrupt is explicit and does not resume the prompt', () {
      final round = _round();
      var committed = _issued(round);
      round.bind(committed);
      final before = round.currentPrompt!;
      committed = _lifecycle(committed, DurableEvidenceCommandKind.pause);
      round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
          committed: committed);
      committed = _lifecycle(committed, DurableEvidenceCommandKind.interrupt);
      round.acknowledgeLifecycle(DurableEvidenceCommandKind.interrupt,
          committed: committed);
      expect(round.session!.status, LearningSessionStatus.interrupted);
      expect(round.session!.revision, 2);
      expect(round.currentPrompt, isNull);
      expect(round.evaluate(before.choices.first.id, prompt: before), isNull);
      expect(round.advance(), isFalse);
      expect(committed.attempts, isEmpty);
      expect(round.completion, isNull);
    });

    for (final suspended in [
      DurableEvidenceCommandKind.pause,
      DurableEvidenceCommandKind.interrupt
    ]) {
      test('resume from $suspended refreshes identity and rejects stale input',
          () {
        final round = _round();
        var committed = _issued(round);
        round.bind(committed);
        final before = round.currentPrompt!;
        final stale = _correct(round);
        committed = _lifecycle(committed, suspended);
        round.acknowledgeLifecycle(suspended, committed: committed);
        committed = _lifecycle(committed, DurableEvidenceCommandKind.resume);
        round.acknowledgeLifecycle(DurableEvidenceCommandKind.resume,
            committed: committed);
        final resumed = round.currentPrompt!;
        expect(resumed, isNot(same(before)));
        expect(resumed.id, before.id);
        expect(resumed.target, before.target);
        expect(resumed.choices.map((choice) => choice.id),
            before.choices.map((choice) => choice.id));
        expect(round.evaluate(stale.choice.id, prompt: before), isNull);
        final outcome = _submit(committed, resumed, true);
        expect(() => round.acknowledgeAnswer(stale, committed: outcome),
            throwsStateError);
        expect(round.completedItemCount, 0);
        expect(round.session!.revision, committed.session.revision);
        round.acknowledgeAnswer(_correct(round), committed: outcome);
        expect(round.completedItemCount, 1);
        expect(round.independentCorrect, 1);
      });
    }

    test('wrong and hint support survive pause, interruption and resume', () {
      final round = _round(length: 1);
      var committed = _issued(round);
      round.bind(committed);
      final prompt = round.currentPrompt!;
      final wrong = round.evaluate(
          prompt.choices.firstWhere((c) => c.glyph != prompt.targetGlyph).id,
          prompt: prompt)!;
      committed = _submit(committed, prompt, false);
      round.acknowledgeAnswer(wrong, committed: committed);
      final afterWrong = round.currentPrompt!;
      committed = _hint(committed, afterWrong);
      round.acknowledgeHint(afterWrong, committed: committed);
      final support = committed.prompt!.toJson();
      for (final kind in [
        DurableEvidenceCommandKind.pause,
        DurableEvidenceCommandKind.interrupt,
        DurableEvidenceCommandKind.resume
      ]) {
        committed = _lifecycle(committed, kind);
        round.acknowledgeLifecycle(kind, committed: committed);
        expect(committed.prompt!.toJson(), support);
        expect(committed.attempts, hasLength(1));
        expect(round.completedItemCount, 0);
        expect(round.independentCorrect, 0);
      }
      final correct = _correct(round);
      committed = _submit(committed, correct.prompt, true);
      round.acknowledgeAnswer(correct, committed: committed);
      expect(committed.attempts.last.result.assistance,
          AssistanceLevel.hintAndRetry);
      expect(round.completion!.assistedCorrectCount, 1);
      expect(round.completion!.independentCorrectCount, 0);
      expect(round.completion!.attemptCount, 2);
    });

    test('pause at matching awaiting-Next keeps the engine position on resume',
        () {
      final round = _round();
      var committed = _issued(round);
      round.bind(committed);
      final correct = _correct(round);
      committed = _submit(committed, correct.prompt, true);
      round.acknowledgeAnswer(correct, committed: committed);
      expect(round.awaitingAdvance, isTrue);
      for (final kind in [
        DurableEvidenceCommandKind.pause,
        DurableEvidenceCommandKind.interrupt
      ]) {
        committed = _lifecycle(committed, kind);
        round.acknowledgeLifecycle(kind, committed: committed);
        expect(round.advance(), isFalse);
        expect(round.currentPrompt, isNull);
        expect(round.awaitingAdvance, isTrue);
        expect(round.completedItemCount, 1);
      }
      committed = _lifecycle(committed, DurableEvidenceCommandKind.resume);
      round.acknowledgeLifecycle(DurableEvidenceCommandKind.resume,
          committed: committed);
      expect(round.currentPrompt, isNull);
      expect(round.awaitingAdvance, isTrue);
      expect(round.advance(), isTrue);
      expect(round.currentPrompt!.id, 'slot.2');
      expect(round.evaluate(correct.choice.id, prompt: correct.prompt), isNull);
      expect(round.independentCorrect, 1);
      expect(committed.attempts, hasLength(1));
    });

    for (final suspended in [
      null,
      DurableEvidenceCommandKind.pause,
      DurableEvidenceCommandKind.interrupt
    ]) {
      test('abandon from $suspended releases views without a completion', () {
        final round = _round();
        var committed = _issued(round);
        round.bind(committed);
        final before = round.currentPrompt!;
        if (suspended != null) {
          committed = _lifecycle(committed, suspended);
          round.acknowledgeLifecycle(suspended, committed: committed);
        }
        final abandoned =
            _lifecycle(committed, DurableEvidenceCommandKind.abandon);
        round.acknowledgeLifecycle(DurableEvidenceCommandKind.abandon,
            committed: abandoned);
        expect(abandoned.session.status, LearningSessionStatus.abandoned);
        expect(abandoned.completion, isNull);
        expect(abandoned.attempts, isEmpty);
        expect(round.invalidated, isTrue);
        expect(round.session, isNull);
        expect(round.currentPrompt, isNull);
        expect(round.completion, isNull);
        expect(round.completedItemCount, 0);
        expect(round.evaluate(before.choices.first.id, prompt: before), isNull);
        expect(() => round.buildPrompt(), throwsStateError);
        expect(
            () => round.acknowledgeLifecycle(DurableEvidenceCommandKind.abandon,
                committed: abandoned),
            throwsStateError);
      });
    }

    test('wrong-kind, unsupported, multiple and unchanged suffixes reject', () {
      final round = _round();
      final initial = _issued(round);
      round.bind(initial);
      final before = round.currentPrompt!;
      final paused = _lifecycle(initial, DurableEvidenceCommandKind.pause);
      final interrupted =
          _lifecycle(initial, DurableEvidenceCommandKind.interrupt);
      final multiple = _lifecycle(paused, DurableEvidenceCommandKind.resume);
      for (final receipt in [initial, interrupted, multiple]) {
        expect(
            () => round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
                committed: receipt),
            throwsStateError);
        expect(round.session!.revision, 0);
        expect(round.currentPrompt, same(before));
      }
      for (final kind in [
        DurableEvidenceCommandKind.beginPrompt,
        DurableEvidenceCommandKind.hint,
        DurableEvidenceCommandKind.attempt,
        DurableEvidenceCommandKind.finish,
        DurableEvidenceCommandKind.resume
      ]) {
        expect(() => round.acknowledgeLifecycle(kind, committed: paused),
            throwsStateError);
      }
      round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
          committed: paused);
      expect(
          () => round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
              committed: paused),
          throwsStateError);
      expect(round.session!.revision, 1);
      expect(round.session!.status, LearningSessionStatus.paused);
      expect(round.completedItemCount, 0);
    });

    test('different learner, issuance or start cannot acknowledge lifecycle',
        () {
      final round = _round();
      final initial = _issued(round);
      round.bind(initial);
      final before = round.currentPrompt!;
      for (final other in [
        _issued(round, learnerId: 'child_b'),
        _issued(round, ordinal: 2),
        _issued(round, start: _started.add(const Duration(seconds: 1)))
      ]) {
        expect(
            () => round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
                committed: _lifecycle(other, DurableEvidenceCommandKind.pause)),
            throwsStateError);
        expect(round.session!.id, initial.session.id);
        expect(round.session!.revision, 0);
        expect(round.currentPrompt, same(before));
      }
    });

    test('single lifecycle suffix cannot conceal changed prompt or outcomes',
        () {
      for (final alternate in ['hint', 'correct', 'target']) {
        final round = _round();
        final initial = _issued(round);
        round.bind(initial);
        final prompt = round.currentPrompt!;
        final wrong = round.evaluate(
            prompt.choices.firstWhere((c) => c.glyph != prompt.targetGlyph).id,
            prompt: prompt)!;
        final confirmedWrong = _submit(initial, prompt, false);
        round.acknowledgeAnswer(wrong, committed: confirmedWrong);
        final checkpointPrompt = round.currentPrompt!;
        final alternative = switch (alternate) {
          'hint' => _hint(initial, prompt),
          'correct' => _submit(initial, prompt, true),
          _ => _submit(
              initial,
              GamePrompt(
                  ordinal: prompt.ordinal,
                  target: gameGlyphReference(prompt.choices
                      .firstWhere((c) => c.glyph != prompt.targetGlyph)
                      .glyph),
                  choices: prompt.choices),
              false),
        };
        // Both histories are valid reducer fixtures with the same revision;
        // only the already-acknowledged scalar checkpoint must be preserved.
        expect(alternative.session.revision, confirmedWrong.session.revision);
        expect(
            () => round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
                committed:
                    _lifecycle(alternative, DurableEvidenceCommandKind.pause)),
            throwsStateError);
        expect(round.currentPrompt, same(checkpointPrompt));
        expect(round.completedItemCount, 0);
        expect(round.independentCorrect, 0);
        round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
            committed:
                _lifecycle(confirmedWrong, DurableEvidenceCommandKind.pause));
        expect(round.session!.status, LearningSessionStatus.paused);
      }
    });

    test('a completed round rejects lifecycle acknowledgements', () {
      final round = _round(length: 1);
      final initial = _issued(round);
      round.bind(initial);
      final correct = _correct(round);
      final completed = _submit(initial, correct.prompt, true);
      round.acknowledgeAnswer(correct, committed: completed);
      for (final kind in [
        DurableEvidenceCommandKind.pause,
        DurableEvidenceCommandKind.interrupt,
        DurableEvidenceCommandKind.resume,
        DurableEvidenceCommandKind.abandon
      ]) {
        expect(() => round.acknowledgeLifecycle(kind, committed: completed),
            throwsStateError);
      }
      expect(round.finished, isTrue);
      expect(round.completion, same(completed.completion));
      expect(round.independentCorrect, 1);
    });

    test('expiry at lifecycle receipt validation latches engine invalidation',
        () {
      var reads = 0;
      var expireOnSecondRead = false;
      final round = _round(clock: () {
        reads++;
        return expireOnSecondRead && reads == 2
            ? _started.add(evidenceDetailRetention)
            : _started;
      });
      final initial = _issued(round);
      round.bind(initial);
      final before = round.currentPrompt!;
      final paused = _lifecycle(initial, DurableEvidenceCommandKind.pause);
      reads = 0;
      expireOnSecondRead = true;
      expect(
          () => round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
              committed: paused),
          throwsA(isA<EvidenceExpired>()));
      expireOnSecondRead = false;
      expect(round.invalidated, isTrue);
      expect(round.session, isNull);
      expect(round.currentPrompt, isNull);
      expect(round.completedItemCount, 0);
      expect(round.evaluate(before.choices.first.id, prompt: before), isNull);
      expect(() => round.bind(initial), throwsStateError);
    });

    test('unbound evaluation remains pure and cannot accept lifecycle receipts',
        () {
      final round = _round();
      final before = round.currentPrompt!;
      expect(_correct(round), isNotNull);
      expect(round.currentPrompt, same(before));
      expect(round.session, isNull);
      expect(
          () => round.acknowledgeLifecycle(DurableEvidenceCommandKind.pause,
              committed:
                  _lifecycle(_issued(round), DurableEvidenceCommandKind.pause)),
          throwsStateError);
      expect(round.currentPrompt, same(before));
      expect(round.invalidated, isFalse);
      expect(round.completedItemCount, 0);
    });
  });
}
