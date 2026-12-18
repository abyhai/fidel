import 'dart:math';

import '../../curriculum/curriculum_reference.dart';
import '../../curriculum/versioned_fidel_catalog.dart';
import '../../learning/durable_evidence.dart';
import '../../learning/learning_evidence.dart';
import '../../reading/word_builder.dart';
import '../family_train.dart';
import '../matching_game.dart';
import 'game_configuration.dart';

/// Choice IDs identify displayed controls only. Neither the selected ID nor the
/// raw selected glyph is added to the durable evidence schema.
final class GameChoice {
  const GameChoice(
      {required this.id, required this.glyph, this.enabled = true});
  final String id, glyph;
  final bool enabled;
}

/// A stable object for one rendered prompt state. After any acknowledgement,
/// even a wrong answer or a hint, earlier snapshots are stale.
final class GamePrompt {
  GamePrompt({
    required this.ordinal,
    required this.target,
    required Iterable<GameChoice> choices,
  }) : choices = List.unmodifiable(choices) {
    if (ordinal < 1 || ordinal > 9007199254740991) {
      throw ArgumentError.value(ordinal, 'ordinal');
    }
    resolveGameGlyph(target);
    final ids = <String>{};
    for (final choice in this.choices) {
      if (choice.id.isEmpty ||
          choice.id != choice.id.trim() ||
          choice.id.length > 128 ||
          !ids.add(choice.id)) {
        throw const FormatException('Invalid or duplicate displayed choice ID');
      }
      gameGlyphReference(choice.glyph);
    }
    if (!this
        .choices
        .any((choice) => choice.enabled && choice.glyph == targetGlyph)) {
      throw const FormatException(
          'The available choices must include the target');
    }
  }
  final int ordinal;
  final CurriculumItemReference target;
  final List<GameChoice> choices;
  String get id => 'slot.$ordinal';
  String get targetGlyph => resolveGameGlyph(target).glyph;
}

/// Pure evaluation of an available control. Assistance is intentionally absent:
/// only the acknowledged durable AssessmentResult classifies that support.
final class GameAnswerEvaluation {
  const GameAnswerEvaluation._(this.prompt, this.choice, this.correct);
  final GamePrompt prompt;
  final GameChoice choice;
  final bool correct;
}

/// A transient engine facade, not another learning session or persistence port.
/// Production consumers must use EvidenceGameDriver and call acknowledge only
/// inside its successful callback, passing that driver's committed snapshot.
abstract class GameRound {
  GameRound({
    required this.activity,
    required this.plannedItemCount,
    DateTime Function()? clock,
  })  : _clock = clock ?? (() => DateTime.now().toUtc()),
        _receipts = _ReceiptGuard(activity, plannedItemCount) {
    if (activity.skill == null ||
        plannedItemCount < 1 ||
        plannedItemCount > 9007199254740991) {
      throw ArgumentError(
          'Expected an existing assessed activity and item count');
    }
  }
  final LearningActivity activity;
  final int plannedItemCount;
  final DateTime Function() _clock;
  final _ReceiptGuard _receipts;
  GamePrompt? _prompt;
  bool _invalidated = false;

  bool get _usable {
    if (_invalidated) {
      return false;
    }
    final expiry = _receipts.expiresAt;
    if (expiry != null && !_clock().isBefore(expiry)) {
      invalidate();
      return false;
    }
    return true;
  }

  bool get invalidated => !_usable;
  bool get _active =>
      _receipts.session == null ||
      _receipts.session!.status == LearningSessionStatus.active;
  T _read<T>(T cleared, T Function() read) {
    if (!_usable) {
      return cleared;
    }
    try {
      final value = read();
      return _usable ? value : cleared;
    } on StateError {
      // The deadline may pass between checking the view and reading an engine
      // hook. Drop that view rather than exposing an expired value or crashing.
      if (_invalidated) {
        return cleared;
      }
      rethrow;
    }
  }

  int get completedItemCount => _read(0, () => engineCompletedItemCount);
  bool get finished => _read(false, () => engineFinished);
  bool get awaitingAdvance => _read(false, () => engineAwaitingAdvance);
  bool get supportsHint;
  SessionCompletion? get completion => _read(null, () => _receipts.completion);
  LearningSession? get session => _read(null, () => _receipts.session);
  int get independentCorrect => _read(0, () => _receipts.independentCorrect);

  GamePrompt? get currentPrompt => _read(null, () {
        if (!_active || engineFinished || engineAwaitingAdvance) {
          return null;
        }
        return _prompt ??= buildPrompt();
      });

  /// Engine adapter hooks. Renderers use evaluate/acknowledge, not these hooks.
  int get engineCompletedItemCount;
  bool get engineFinished;
  bool get engineAwaitingAdvance;
  GamePrompt buildPrompt();
  bool applyAcknowledgedAnswer(
      GameAnswerEvaluation answer, AssessmentResult committedResult);
  void applyAcknowledgedHint();
  bool advanceEngine();
  void releaseEngine();

  /// Call when the driver expires, loses its learner, requires a new round, or
  /// is disposed. A released round cannot be rebound or expose cached content.
  void invalidate() {
    if (_invalidated) {
      return;
    }
    _invalidated = true;
    _prompt = null;
    _receipts.clear();
    releaseEngine();
  }

  void bind(DurableEvidenceSession committed) {
    if (!_usable) {
      throw StateError('The round was invalidated');
    }
    _requireLive(committed);
    _receipts.bind(committed);
  }

  void _requireLive(DurableEvidenceSession committed) {
    try {
      committed.requireLive(_clock());
    } on EvidenceExpired {
      // Latch an observed deadline even if a later clock correction moves back.
      invalidate();
      rethrow;
    }
  }

  GameAnswerEvaluation? evaluate(String choiceId,
      {required GamePrompt prompt}) {
    if (!identical(currentPrompt, prompt)) {
      return null;
    }
    final choice = prompt.choices
        .where((choice) => choice.id == choiceId && choice.enabled)
        .firstOrNull;
    if (choice == null) {
      return null;
    }
    return GameAnswerEvaluation._(
        prompt, choice, choice.glyph == prompt.targetGlyph);
  }

  void acknowledgeAnswer(GameAnswerEvaluation answer,
      {required DurableEvidenceSession committed}) {
    final evaluated = evaluate(answer.choice.id, prompt: answer.prompt);
    if (evaluated == null ||
        !identical(evaluated.choice, answer.choice) ||
        evaluated.correct != answer.correct) {
      throw StateError('The evaluated prompt or choice is stale');
    }
    _requireLive(committed);
    final result = _receipts.answer(answer, committed);
    if (applyAcknowledgedAnswer(answer, result) != result.correct) {
      throw StateError('Engine result differs from acknowledged evidence');
    }
    _receipts.accept(committed);
    _prompt = null;
  }

  void acknowledgeHint(GamePrompt prompt,
      {required DurableEvidenceSession committed}) {
    if (!supportsHint || !identical(currentPrompt, prompt)) {
      throw StateError('This prompt cannot acknowledge a hint');
    }
    _requireLive(committed);
    _receipts.hint(prompt, committed);
    applyAcknowledgedHint();
    _receipts.accept(committed);
    _prompt = null;
  }

  /// Accept one explicit lifecycle receipt without replaying engine actions or
  /// retaining another command history. The repository validates full history.
  /// Resume replaces prompt identity, so callbacks captured before suspension
  /// cannot evaluate or acknowledge a new turn with their old snapshot.
  void acknowledgeLifecycle(DurableEvidenceCommandKind expected,
      {required DurableEvidenceSession committed}) {
    if (!_usable) {
      throw StateError('The round was invalidated');
    }
    _requireLive(committed);
    _receipts.lifecycle(expected, committed);
    _receipts.accept(committed);
    _prompt = null;
    if (expected == DurableEvidenceCommandKind.abandon) {
      invalidate();
    }
  }

  bool advance() {
    if (!_active || !awaitingAdvance || finished || !advanceEngine()) {
      return false;
    }
    _prompt = null;
    return true;
  }
}

final class MatchingGameRound extends GameRound {
  MatchingGameRound({
    required LearningActivity activity,
    required MatchingConfiguration configuration,
    required Random random,
    super.clock,
  })  : _engineState = MatchingSession(
          random: random,
          length: configuration.length,
          choiceCount: configuration.choices,
          confusionChoices: configuration.confusionChoices,
          reviewTargets: configuration.reviewTargets
              .map((ref) => resolveGameGlyph(ref).glyph),
        ),
        super(activity: activity, plannedItemCount: configuration.length) {
    if (activity.kind != LearningActivityKind.detective &&
        activity.kind != LearningActivityKind.personalizedPractice) {
      throw ArgumentError.value(
          activity, 'activity', 'Expected visual matching');
    }
  }
  MatchingSession? _engineState;
  MatchingSession get _engine {
    if (invalidated || _engineState == null) {
      throw StateError('The round was invalidated');
    }
    return _engineState!;
  }

  @override
  int get engineCompletedItemCount => _engine.completed;
  @override
  bool get engineFinished => _engine.finished;
  @override
  bool get engineAwaitingAdvance => _engine.answered && !_engine.finished;
  @override
  bool get supportsHint => true;
  @override
  GamePrompt buildPrompt() => GamePrompt(
        ordinal: _engine.completed + 1,
        target: gameGlyphReference(_engine.question.target),
        choices: [
          for (final glyph in _engine.question.choices)
            GameChoice(id: glyph, glyph: glyph)
        ],
      );
  @override
  bool applyAcknowledgedAnswer(
      GameAnswerEvaluation answer, AssessmentResult committedResult) {
    if (committedResult.assistance != AssistanceLevel.none) {
      _engine.hint();
    }
    return _engine.answer(answer.choice.glyph);
  }

  @override
  void applyAcknowledgedHint() => _engine.hint();
  @override
  void releaseEngine() => _engineState = null;
  @override
  bool advanceEngine() {
    _engine.next();
    return true;
  }
}

final class FamilyTrainGameRound extends GameRound {
  FamilyTrainGameRound({required Random random, super.clock})
      : _engineState = FamilyTrain(random),
        super(
            activity: const LearningActivity(LearningActivityKind.familyTrain),
            plannedItemCount: 7);
  FamilyTrain? _engineState;
  FamilyTrain get _engine {
    if (invalidated || _engineState == null) {
      throw StateError('The round was invalidated');
    }
    return _engineState!;
  }

  @override
  int get engineCompletedItemCount => _engine.position;
  @override
  bool get engineFinished => _engine.finished;
  @override
  bool get engineAwaitingAdvance => false;
  @override
  bool get supportsHint => true;
  @override
  GamePrompt buildPrompt() => GamePrompt(
        ordinal: _engine.position + 1,
        target: gameGlyphReference(_engine.target!),
        choices: [
          for (final glyph in _engine.choices)
            GameChoice(
                id: glyph,
                glyph: glyph,
                enabled: !_engine.orders.take(_engine.position).contains(glyph))
        ],
      );
  @override
  bool applyAcknowledgedAnswer(
          GameAnswerEvaluation answer, AssessmentResult committedResult) =>
      _engine.answer(answer.choice.glyph);
  @override
  void applyAcknowledgedHint() => _engine.hint();
  @override
  void releaseEngine() => _engineState = null;
  @override
  bool advanceEngine() => false;
}

final class WordBuilderGameRound extends GameRound {
  WordBuilderGameRound({
    required WordBuilderConfiguration configuration,
    required Random random,
    super.clock,
  })  : _engineState = WordBuilder(configuration.word, random),
        super(
            activity: const LearningActivity(LearningActivityKind.wordBuilder),
            plannedItemCount: configuration.word.letters.length);
  WordBuilder? _engineState;
  WordBuilder get _engine {
    if (invalidated || _engineState == null) {
      throw StateError('The round was invalidated');
    }
    return _engineState!;
  }

  @override
  int get engineCompletedItemCount => _engine.position;
  @override
  bool get engineFinished => _engine.finished;
  @override
  bool get engineAwaitingAdvance => false;
  @override
  bool get supportsHint => false;
  @override
  GamePrompt buildPrompt() => GamePrompt(
        ordinal: _engine.position + 1,
        target: gameGlyphReference(_engine.word.letters[_engine.position]),
        choices: [
          for (var index = 0; index < _engine.tiles.length; index++)
            GameChoice(
                id: 'tile.$index',
                glyph: _engine.tiles[index],
                enabled: !_engine.used(index))
        ],
      );
  @override
  bool applyAcknowledgedAnswer(
          GameAnswerEvaluation answer, AssessmentResult committedResult) =>
      _engine.select(int.parse(answer.choice.id.substring('tile.'.length)));
  @override
  void applyAcknowledgedHint() => throw StateError('Word copying has no hint');
  @override
  void releaseEngine() => _engineState = null;
  @override
  bool advanceEngine() => false;
}

/// Checks acknowledgement shape and continuity; it cannot prove I/O occurred.
/// EvidenceGameDriver remains responsible for persistence, exact retries,
/// expiry, learner incarnation, busy state and cross-window reconciliation.
final class _ReceiptGuard {
  _ReceiptGuard(this.activity, this.plannedItemCount);
  final LearningActivity activity;
  final int plannedItemCount;
  SessionIssueCommand? _issue;
  LearningSession? session;
  SessionCompletion? completion;
  DateTime? expiresAt;
  String? _promptId;
  CurriculumItemReference? _promptItem;
  bool _resolved = false, _hintUsed = false, _priorIncorrect = false;
  int _attemptCount = 0,
      _promptAttemptCount = 0,
      _completedCount = 0,
      _incorrectCount = 0,
      _assistedCorrectCount = 0,
      independentCorrect = 0;

  void bind(DurableEvidenceSession value) {
    if (_issue != null ||
        value.session.activity != activity ||
        value.session.curriculumVersion !=
            VersionedFidelCatalog.currentVersion ||
        value.session.plannedItemCount != plannedItemCount ||
        value.session.status != LearningSessionStatus.active ||
        value.session.revision != 0 ||
        value.receipts.isNotEmpty ||
        value.attempts.isNotEmpty ||
        value.prompt != null ||
        value.completion != null) {
      throw StateError('Bind a fresh acknowledged session for this round');
    }
    _issue = value.issue;
    expiresAt = value.expiresAt;
    accept(value);
  }

  List<DurableEvidenceCommand> _suffix(DurableEvidenceSession next) {
    final previous = session;
    if (previous == null ||
        _issue?.matches(next.issue) != true ||
        previous.startedAt != next.session.startedAt ||
        next.expiresAt != expiresAt ||
        next.session.revision <= previous.revision) {
      throw StateError('Acknowledgement changed binding or did not advance');
    }
    // The repository/driver validate full history. Keep only the current scalar
    // checkpoint here, and inspect the passed acknowledgement's new commands.
    final suffix = next.receipts.values
        .where((command) => command.expectedRevision >= previous.revision)
        .toList()
      ..sort((a, b) => a.expectedRevision.compareTo(b.expectedRevision));
    if (suffix.length != next.session.revision - previous.revision) {
      throw StateError('Acknowledgement has a revision gap');
    }
    return suffix;
  }

  void _commands(List<DurableEvidenceCommand> suffix,
      List<DurableEvidenceCommandKind> expected, GamePrompt prompt) {
    if (suffix.length != expected.length) {
      throw StateError('Acknowledgement contains unrelated commands');
    }
    for (var index = 0; index < expected.length; index++) {
      final command = suffix[index];
      if (command.kind != expected[index] ||
          (command.kind == DurableEvidenceCommandKind.beginPrompt &&
              (command.promptId != prompt.id ||
                  command.item != prompt.target))) {
        throw StateError('Acknowledgement differs from the evaluated prompt');
      }
    }
  }

  bool _needsBegin(GamePrompt prompt) {
    if (session == null) {
      throw StateError('Bind a session first');
    }
    if (prompt.ordinal != _completedCount + 1) {
      throw StateError(
          'The displayed prompt skipped the acknowledged position');
    }
    if (_promptId == prompt.id) {
      if (_promptItem != prompt.target || _resolved) {
        throw StateError('The acknowledged prompt no longer accepts answers');
      }
      return false;
    }
    if (_promptId != null && !_resolved) {
      throw StateError('The preceding acknowledged prompt is unresolved');
    }
    return true;
  }

  AssessmentResult answer(
      GameAnswerEvaluation answer, DurableEvidenceSession next) {
    final suffix = _suffix(next);
    final begins = _needsBegin(answer.prompt);
    final finishes = answer.correct && _completedCount + 1 == plannedItemCount;
    _commands(
        suffix,
        [
          if (begins) DurableEvidenceCommandKind.beginPrompt,
          DurableEvidenceCommandKind.attempt,
          if (finishes) DurableEvidenceCommandKind.finish,
        ],
        answer.prompt);
    if (next.attempts.length != _attemptCount + 1 ||
        next.session.status !=
            (finishes
                ? LearningSessionStatus.completed
                : LearningSessionStatus.active) ||
        (finishes && next.completion == null)) {
      throw StateError('Expected one acknowledged outcome and final receipt');
    }
    final attempt = next.attempts.last;
    final support = begins
        ? const AssistanceState()
        : AssistanceState(hintUsed: _hintUsed, priorIncorrect: _priorIncorrect);
    if (attempt.promptId != answer.prompt.id ||
        attempt.item != answer.prompt.target ||
        attempt.result !=
            AssessmentResult.evaluate(
                correct: answer.correct, support: support)) {
      throw StateError('Acknowledged result differs from the evaluated answer');
    }
    return attempt.result;
  }

  void hint(GamePrompt prompt, DurableEvidenceSession next) {
    final suffix = _suffix(next);
    _commands(
        suffix,
        [
          if (_needsBegin(prompt)) DurableEvidenceCommandKind.beginPrompt,
          DurableEvidenceCommandKind.hint,
        ],
        prompt);
    if (next.attempts.length != _attemptCount ||
        next.session.status != LearningSessionStatus.active ||
        next.prompt?.id != prompt.id ||
        next.prompt?.item != prompt.target ||
        next.prompt?.hintUsed != true) {
      throw StateError('Expected acknowledged support without an outcome');
    }
  }

  void lifecycle(
      DurableEvidenceCommandKind expected, DurableEvidenceSession next) {
    final previous = session;
    if (previous == null || previous.terminal) {
      throw StateError('A live bound session is required');
    }
    final status = previous.status;
    final target = switch (expected) {
      DurableEvidenceCommandKind.pause
          when status == LearningSessionStatus.active =>
        LearningSessionStatus.paused,
      DurableEvidenceCommandKind.interrupt
          when status == LearningSessionStatus.active ||
              status == LearningSessionStatus.paused =>
        LearningSessionStatus.interrupted,
      DurableEvidenceCommandKind.resume
          when status == LearningSessionStatus.paused ||
              status == LearningSessionStatus.interrupted =>
        LearningSessionStatus.active,
      DurableEvidenceCommandKind.abandon => LearningSessionStatus.abandoned,
      _ => throw StateError('Invalid explicit lifecycle transition'),
    };
    final suffix = _suffix(next);
    if (suffix.length != 1 ||
        suffix.single.kind != expected ||
        suffix.single.sessionId != previous.id ||
        suffix.single.expectedRevision != previous.revision ||
        next.session.revision != previous.revision + 1 ||
        next.session.status != target ||
        next.session.id != previous.id ||
        next.session.learnerId != previous.learnerId ||
        next.session.activity != previous.activity ||
        next.session.curriculumVersion != previous.curriculumVersion ||
        next.session.plannedItemCount != previous.plannedItemCount ||
        next.prompt?.id != _promptId ||
        next.prompt?.item != _promptItem ||
        (next.prompt?.resolved ?? false) != _resolved ||
        (next.prompt?.hintUsed ?? false) != _hintUsed ||
        (next.prompt?.priorIncorrect ?? false) != _priorIncorrect ||
        (next.prompt?.attemptCount ?? 0) != _promptAttemptCount ||
        next.attempts.length != _attemptCount ||
        next.completedItemCount != _completedCount ||
        next.attempts.where((a) => !a.result.correct).length !=
            _incorrectCount ||
        next.attempts.where((a) => a.result.independentlyCorrect).length !=
            independentCorrect ||
        next.attempts
                .where(
                    (a) => a.result.correct && !a.result.independentlyCorrect)
                .length !=
            _assistedCorrectCount ||
        completion != null ||
        next.completion != null) {
      throw StateError(
          'Lifecycle acknowledgement changed the round checkpoint');
    }
  }

  void accept(DurableEvidenceSession committed) {
    if (committed.attempts.length == _attemptCount + 1) {
      final result = committed.attempts.last.result;
      if (result.correct) {
        _completedCount++;
      }
      if (result.independentlyCorrect) {
        independentCorrect++;
      }
      if (!result.correct) {
        _incorrectCount++;
      } else if (!result.independentlyCorrect) {
        _assistedCorrectCount++;
      }
    }
    session = committed.session;
    completion = committed.completion;
    _promptId = committed.prompt?.id;
    _promptItem = committed.prompt?.item;
    _resolved = committed.prompt?.resolved ?? false;
    _hintUsed = committed.prompt?.hintUsed ?? false;
    _priorIncorrect = committed.prompt?.priorIncorrect ?? false;
    _promptAttemptCount = committed.prompt?.attemptCount ?? 0;
    _attemptCount = committed.attempts.length;
  }

  void clear() {
    _issue = null;
    session = null;
    completion = null;
    expiresAt = null;
    _promptId = null;
    _promptItem = null;
    _resolved = _hintUsed = _priorIncorrect = false;
    _attemptCount = _promptAttemptCount = _completedCount =
        _incorrectCount = _assistedCorrectCount = independentCorrect = 0;
  }
}
