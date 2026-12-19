import '../curriculum/curriculum_reference.dart';
import '../curriculum/versioned_fidel_catalog.dart';
import '../games/life_play.dart';
import '../games/life_play_rewards.dart';
import 'evidence_commit_contract.dart';
import 'learning_evidence.dart';
import '../progress/retained_skill_progress.dart';
import '../progress/skill_mastery.dart';
import '../progress/adventure_progress.dart';

const evidenceDetailRetention = Duration(days: 90);
const _schema = '1';
const _maximumInteger = 9007199254740991;
const _maximumTimestamp = 8640000000000000;

final class EvidenceExpired extends StateError {
  EvidenceExpired([super.message = 'Learning session is expired or unknown']);
}

final class EvidenceLearnerMissing extends StateError {
  EvidenceLearnerMissing(
      [super.message = 'The bound learner no longer exists']);
}

/// Unlinked database counters fence deleted sessions and learner incarnations.
final class EvidenceMetadata {
  EvidenceMetadata({
    required this.databaseNonce,
    this.lastSessionOrdinal = 0,
    this.lastLearnerGeneration = 0,
    required DateTime observedNow,
  }) : observedNow = _utc(observedNow) {
    _nonce(databaseNonce);
    _count(lastSessionOrdinal);
    _count(lastLearnerGeneration);
  }

  final String databaseNonce;
  final int lastSessionOrdinal, lastLearnerGeneration;
  final DateTime observedNow;
  int get observedNowMs => observedNow.millisecondsSinceEpoch;

  EvidenceMetadata observe(DateTime now) {
    final canonical = _utc(now);
    return EvidenceMetadata(
        databaseNonce: databaseNonce,
        lastSessionOrdinal: lastSessionOrdinal,
        lastLearnerGeneration: lastLearnerGeneration,
        observedNow: canonical.isAfter(observedNow) ? canonical : observedNow);
  }

  EvidenceMetadata issueNext() => EvidenceMetadata(
      databaseNonce: databaseNonce,
      lastSessionOrdinal: _increment(lastSessionOrdinal),
      lastLearnerGeneration: lastLearnerGeneration,
      observedNow: observedNow);

  EvidenceMetadata allocateLearner() => EvidenceMetadata(
      databaseNonce: databaseNonce,
      lastSessionOrdinal: lastSessionOrdinal,
      lastLearnerGeneration: _increment(lastLearnerGeneration),
      observedNow: observedNow);

  Map<String, Object> toJson() => {
        'id': 'evidence',
        'schemaVersion': _schema,
        'databaseNonce': databaseNonce,
        'lastSessionOrdinal': lastSessionOrdinal,
        'lastLearnerGeneration': lastLearnerGeneration,
        'observedNowMs': observedNowMs,
      };

  factory EvidenceMetadata.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'id',
      'schemaVersion',
      'databaseNonce',
      'lastSessionOrdinal',
      'lastLearnerGeneration',
      'observedNowMs'
    });
    if (json['id'] != 'evidence') {
      throw const FormatException('Invalid evidence metadata ID');
    }
    return EvidenceMetadata(
        databaseNonce: _string(json['databaseNonce']),
        lastSessionOrdinal: _integer(json['lastSessionOrdinal']),
        lastLearnerGeneration: _integer(json['lastLearnerGeneration']),
        observedNow: _time(json['observedNowMs']));
  }
}

final class EvidenceLearnerIncarnation {
  EvidenceLearnerIncarnation(
      {required this.profileId, required this.generation}) {
    _learner(profileId);
    _count(generation, minimum: 1);
  }
  final String profileId;
  final int generation;
  Map<String, Object> toJson() => {
        'schemaVersion': _schema,
        'profileId': profileId,
        'generation': generation,
      };
  factory EvidenceLearnerIncarnation.fromJson(Map<String, Object?> json) {
    _keys(json, {'schemaVersion', 'profileId', 'generation'});
    return EvidenceLearnerIncarnation(
        profileId: _string(json['profileId']),
        generation: _integer(json['generation'], minimum: 1));
  }
}

final class SessionIssueTicket {
  SessionIssueTicket(
      {required this.databaseNonce,
      required this.nextOrdinal,
      required this.learnerId,
      required this.learnerGeneration}) {
    _nonce(databaseNonce);
    _count(nextOrdinal, minimum: 1);
    _learner(learnerId);
    _count(learnerGeneration, minimum: 1);
  }
  final String databaseNonce, learnerId;
  final int nextOrdinal, learnerGeneration;
  String get sessionId => 'e.$databaseNonce.$nextOrdinal';
  bool matches(SessionIssueTicket other) => _sameJson(toJson(), other.toJson());
  Map<String, Object> toJson() => {
        'schemaVersion': _schema,
        'databaseNonce': databaseNonce,
        'nextOrdinal': nextOrdinal,
        'learnerId': learnerId,
        'learnerGeneration': learnerGeneration,
      };
  factory SessionIssueTicket.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'databaseNonce',
      'nextOrdinal',
      'learnerId',
      'learnerGeneration'
    });
    return SessionIssueTicket(
        databaseNonce: _string(json['databaseNonce']),
        nextOrdinal: _integer(json['nextOrdinal'], minimum: 1),
        learnerId: _string(json['learnerId']),
        learnerGeneration: _integer(json['learnerGeneration'], minimum: 1));
  }
}

/// Persisted by preparation before a ticket can issue a learning session.
final class EvidenceSessionReservation {
  EvidenceSessionReservation(
      {required this.ticket, required DateTime reservedAt})
      : reservedAt = _utc(reservedAt) {
    _expiry(this.reservedAt);
  }
  final SessionIssueTicket ticket;
  final DateTime reservedAt;
  String get sessionId => ticket.sessionId;
  DateTime get expiresAt => _expiry(reservedAt);
  int get expiresAtMs => expiresAt.millisecondsSinceEpoch;
  void requireLive(DateTime now) => _requireLive(reservedAt, now);
  Map<String, Object> toJson() => {
        'schemaVersion': _schema,
        'ticket': ticket.toJson(),
        'reservedAtMs': reservedAt.millisecondsSinceEpoch,
      };
  factory EvidenceSessionReservation.fromJson(Map<String, Object?> json) {
    _keys(json, {'schemaVersion', 'ticket', 'reservedAtMs'});
    return EvidenceSessionReservation(
        ticket: SessionIssueTicket.fromJson(_object(json['ticket'])),
        reservedAt: _time(json['reservedAtMs']));
  }
}

final class SessionIssueCommand {
  SessionIssueCommand(
      {required this.ticket,
      required this.activity,
      required this.curriculumVersion,
      required this.plannedItemCount}) {
    if (activity.skill == null ||
        curriculumVersion != VersionedFidelCatalog.currentVersion) {
      throw const FormatException(
          'Unsupported assessed activity or curriculum snapshot');
    }
    _count(plannedItemCount, minimum: 1);
  }
  final SessionIssueTicket ticket;
  final LearningActivity activity;
  final String curriculumVersion;
  final int plannedItemCount;
  String get sessionId => ticket.sessionId;
  bool matches(SessionIssueCommand other) =>
      _sameJson(toJson(), other.toJson());
  Map<String, Object> toJson() => {
        'schemaVersion': _schema,
        'ticket': ticket.toJson(),
        'activity': activity.toJson(),
        'curriculumVersion': curriculumVersion,
        'plannedItemCount': plannedItemCount,
      };
  factory SessionIssueCommand.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'ticket',
      'activity',
      'curriculumVersion',
      'plannedItemCount'
    });
    return SessionIssueCommand(
        ticket: SessionIssueTicket.fromJson(_object(json['ticket'])),
        activity: LearningActivity.fromJson(_object(json['activity'])),
        curriculumVersion: _string(json['curriculumVersion']),
        plannedItemCount: _integer(json['plannedItemCount'], minimum: 1));
  }
}

enum DurableEvidenceCommandKind {
  beginPrompt,
  hint,
  attempt,
  pause,
  interrupt,
  resume,
  abandon,
  finish
}

final class DurableEvidenceCommand {
  DurableEvidenceCommand._(
      {required this.sessionId,
      required this.expectedRevision,
      required this.kind,
      this.promptId,
      this.item,
      this.correct,
      this.occurredAt,
      this.completedAt}) {
    _sessionId(sessionId);
    _count(expectedRevision);
    _increment(expectedRevision);
  }
  factory DurableEvidenceCommand.beginPrompt(
      {required String sessionId,
      required int expectedRevision,
      required String promptId,
      required CurriculumItemReference item}) {
    validateLearningEvidenceId(promptId);
    _knownGlyph(item);
    return DurableEvidenceCommand._(
        sessionId: sessionId,
        expectedRevision: expectedRevision,
        kind: DurableEvidenceCommandKind.beginPrompt,
        promptId: promptId,
        item: item);
  }
  factory DurableEvidenceCommand.hint(
          {required String sessionId, required int expectedRevision}) =>
      DurableEvidenceCommand._(
          sessionId: sessionId,
          expectedRevision: expectedRevision,
          kind: DurableEvidenceCommandKind.hint);
  factory DurableEvidenceCommand.attempt(
          {required String sessionId,
          required int expectedRevision,
          required bool correct,
          required DateTime occurredAt}) =>
      DurableEvidenceCommand._(
          sessionId: sessionId,
          expectedRevision: expectedRevision,
          kind: DurableEvidenceCommandKind.attempt,
          correct: correct,
          occurredAt: _utc(occurredAt));
  factory DurableEvidenceCommand.pause(
          {required String sessionId, required int expectedRevision}) =>
      DurableEvidenceCommand._(
          sessionId: sessionId,
          expectedRevision: expectedRevision,
          kind: DurableEvidenceCommandKind.pause);
  factory DurableEvidenceCommand.interrupt(
          {required String sessionId, required int expectedRevision}) =>
      DurableEvidenceCommand._(
          sessionId: sessionId,
          expectedRevision: expectedRevision,
          kind: DurableEvidenceCommandKind.interrupt);
  factory DurableEvidenceCommand.resume(
          {required String sessionId, required int expectedRevision}) =>
      DurableEvidenceCommand._(
          sessionId: sessionId,
          expectedRevision: expectedRevision,
          kind: DurableEvidenceCommandKind.resume);
  factory DurableEvidenceCommand.abandon(
          {required String sessionId, required int expectedRevision}) =>
      DurableEvidenceCommand._(
          sessionId: sessionId,
          expectedRevision: expectedRevision,
          kind: DurableEvidenceCommandKind.abandon);
  factory DurableEvidenceCommand.finish(
          {required String sessionId,
          required int expectedRevision,
          required DateTime completedAt}) =>
      DurableEvidenceCommand._(
          sessionId: sessionId,
          expectedRevision: expectedRevision,
          kind: DurableEvidenceCommandKind.finish,
          completedAt: _utc(completedAt));

  final String sessionId;
  final int expectedRevision;
  final DurableEvidenceCommandKind kind;
  final String? promptId;
  final CurriculumItemReference? item;
  final bool? correct;
  final DateTime? occurredAt, completedAt;
  String get id => '$sessionId.c.${expectedRevision + 1}';
  bool matches(DurableEvidenceCommand other) =>
      _sameJson(toJson(), other.toJson());
  Map<String, Object> toJson() => {
        'schemaVersion': _schema,
        'sessionId': sessionId,
        'expectedRevision': expectedRevision,
        'kind': kind.name,
        if (kind == DurableEvidenceCommandKind.beginPrompt) ...{
          'promptId': promptId!,
          'item': item!.toJson()
        },
        if (kind == DurableEvidenceCommandKind.attempt) ...{
          'correct': correct!,
          'occurredAtMs': occurredAt!.millisecondsSinceEpoch
        },
        if (kind == DurableEvidenceCommandKind.finish)
          'completedAtMs': completedAt!.millisecondsSinceEpoch,
      };
  factory DurableEvidenceCommand.fromJson(Map<String, Object?> json) {
    final kind = DurableEvidenceCommandKind.values
        .where((kind) => kind.name == json['kind'])
        .firstOrNull;
    if (kind == null) {
      throw const FormatException('Unknown durable command kind');
    }
    _keys(json, {
      'schemaVersion',
      'sessionId',
      'expectedRevision',
      'kind',
      if (kind == DurableEvidenceCommandKind.beginPrompt) ...[
        'promptId',
        'item'
      ],
      if (kind == DurableEvidenceCommandKind.attempt) ...[
        'correct',
        'occurredAtMs'
      ],
      if (kind == DurableEvidenceCommandKind.finish) 'completedAtMs',
    });
    final id = _string(json['sessionId']);
    final revision = _integer(json['expectedRevision']);
    return switch (kind) {
      DurableEvidenceCommandKind.beginPrompt =>
        DurableEvidenceCommand.beginPrompt(
            sessionId: id,
            expectedRevision: revision,
            promptId: _string(json['promptId']),
            item: CurriculumItemReference.fromJson(_object(json['item']))),
      DurableEvidenceCommandKind.hint =>
        DurableEvidenceCommand.hint(sessionId: id, expectedRevision: revision),
      DurableEvidenceCommandKind.attempt => DurableEvidenceCommand.attempt(
          sessionId: id,
          expectedRevision: revision,
          correct: _boolean(json['correct']),
          occurredAt: _time(json['occurredAtMs'])),
      DurableEvidenceCommandKind.pause =>
        DurableEvidenceCommand.pause(sessionId: id, expectedRevision: revision),
      DurableEvidenceCommandKind.interrupt => DurableEvidenceCommand.interrupt(
          sessionId: id, expectedRevision: revision),
      DurableEvidenceCommandKind.resume => DurableEvidenceCommand.resume(
          sessionId: id, expectedRevision: revision),
      DurableEvidenceCommandKind.abandon => DurableEvidenceCommand.abandon(
          sessionId: id, expectedRevision: revision),
      DurableEvidenceCommandKind.finish => DurableEvidenceCommand.finish(
          sessionId: id,
          expectedRevision: revision,
          completedAt: _time(json['completedAtMs'])),
    };
  }
}

final class DurablePromptState {
  DurablePromptState._(
      {required this.id,
      required this.item,
      this.hintUsed = false,
      this.priorIncorrect = false,
      this.resolved = false,
      this.attemptCount = 0});
  final String id;
  final CurriculumItemReference item;
  final bool hintUsed, priorIncorrect, resolved;
  final int attemptCount;
  String get promptId => id;
  Map<String, Object> toJson() => {
        'schemaVersion': _schema,
        'id': id,
        'item': item.toJson(),
        'hintUsed': hintUsed,
        'priorIncorrect': priorIncorrect,
        'resolved': resolved,
        'attemptCount': attemptCount,
      };
}

final class DurableEvidenceSession {
  DurableEvidenceSession._(
      {required this.issue,
      required this.session,
      this.prompt,
      Iterable<LearningAttempt> attempts = const [],
      Map<String, DurableEvidenceCommand> receipts = const {},
      this.completion})
      : attempts = List.unmodifiable(attempts),
        receipts = Map.unmodifiable(receipts);

  final SessionIssueCommand issue;
  final LearningSession session;
  final DurablePromptState? prompt;
  final List<LearningAttempt> attempts;
  final Map<String, DurableEvidenceCommand> receipts;
  final SessionCompletion? completion;
  DateTime get expiresAt => _expiry(session.startedAt);
  int get expiresAtMs => expiresAt.millisecondsSinceEpoch;
  int get completedItemCount =>
      attempts.where((attempt) => attempt.result.correct).length;
  bool matchesIssue(SessionIssueCommand command) => issue.matches(command);

  /// Adapters call this with the monotonic observed clock inside the same
  /// transaction, before reducing, replaying or exposing retained detail.
  void requireLive(DateTime now) => _requireLive(session.startedAt, now);

  Map<String, Object?> toJson() => {
        'schemaVersion': _schema,
        'issue': issue.toJson(),
        'session': session.toJson(),
        'prompt': prompt?.toJson(),
        'attempts': attempts.map((attempt) => attempt.toJson()).toList(),
        'receipts': {
          for (final entry in receipts.entries) entry.key: entry.value.toJson()
        },
        'completion': completion?.toJson(),
      };

  factory DurableEvidenceSession.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'issue',
      'session',
      'prompt',
      'attempts',
      'receipts',
      'completion'
    });
    final issue = SessionIssueCommand.fromJson(_object(json['issue']));
    final saved = LearningSession.fromJson(_object(json['session']));
    final commands = <DurableEvidenceCommand>[];
    for (final entry in _object(json['receipts']).entries) {
      final command = DurableEvidenceCommand.fromJson(_object(entry.value));
      if (entry.key != command.id) {
        throw const FormatException('Receipt key differs from its command');
      }
      commands.add(command);
    }
    commands.sort((first, second) =>
        first.expectedRevision.compareTo(second.expectedRevision));
    var restored = createEvidenceSession(issue, saved.startedAt);
    try {
      for (final command in commands) {
        restored = reduceEvidenceCommand(restored, command).next;
      }
    } on StateError {
      throw const FormatException('Inconsistent durable command history');
    }
    // Reconstructing the envelope also checks every derived attempt, sticky
    // support bit, lifecycle transition, count and receipt without adapter logic.
    if (!_sameJson(restored.toJson(), json)) {
      throw const FormatException(
          'Stored session differs from committed commands');
    }
    return restored;
  }
}

DurableEvidenceSession createEvidenceSession(
    SessionIssueCommand command, DateTime startedAt) {
  final start = _utc(startedAt);
  _expiry(start);
  return DurableEvidenceSession._(
      issue: command,
      session: LearningSession(
        id: command.sessionId,
        learnerId: command.ticket.learnerId,
        activity: command.activity,
        curriculumVersion: command.curriculumVersion,
        startedAt: start,
        plannedItemCount: command.plannedItemCount,
      ));
}

final class EvidenceReduction {
  const EvidenceReduction._(
      {required this.next,
      this.attempt,
      this.completion,
      this.replayed = false});
  final DurableEvidenceSession next;
  final LearningAttempt? attempt;
  final SessionCompletion? completion;
  final bool replayed;

  bool get projectsLegacyMastery => legacyMasteryGlyph != null;
  String? get legacyMasteryGlyph => !replayed &&
          attempt != null &&
          next.session.activity.kind ==
              LearningActivityKind.personalizedPractice
      ? _knownGlyph(attempt!.item).glyph
      : null;
}

/// Deterministic persisted transition. The adapter validates live reservation/
/// learner incarnation and calls requireLive(effectiveNow) in its transaction.
/// Local pending UI transitions never count as committed repository revisions.
EvidenceReduction reduceEvidenceCommand(
    DurableEvidenceSession current, DurableEvidenceCommand command) {
  if (command.sessionId != current.session.id) {
    throw EvidenceConflict('Command belongs to another session');
  }
  final known = current.receipts[command.id];
  if (known != null) {
    if (!known.matches(command)) {
      throw EvidenceConflict('Command slot was reused with different data');
    }
    LearningAttempt? attempt;
    if (command.kind == DurableEvidenceCommandKind.attempt) {
      final sequence = current.receipts.values
          .where((receipt) =>
              receipt.kind == DurableEvidenceCommandKind.attempt &&
              receipt.expectedRevision <= command.expectedRevision)
          .length;
      attempt = current.attempts[sequence - 1];
    }
    return EvidenceReduction._(
        next: current,
        attempt: attempt,
        completion: command.kind == DurableEvidenceCommandKind.finish
            ? current.completion
            : null,
        replayed: true);
  }
  if (command.expectedRevision != current.session.revision) {
    throw EvidenceConflict('Command revision is stale or has a gap');
  }
  if (current.session.terminal) {
    throw EvidenceConflict('The session is terminal');
  }
  var status = current.session.status;
  var prompt = current.prompt;
  LearningAttempt? attempt;
  SessionCompletion? completion;
  void active() {
    if (status != LearningSessionStatus.active) {
      throw EvidenceConflict('An active session is required');
    }
  }

  void openPrompt() {
    active();
    if (prompt == null || prompt.resolved) {
      throw EvidenceConflict('An unresolved prompt is required');
    }
  }

  switch (command.kind) {
    case DurableEvidenceCommandKind.beginPrompt:
      active();
      if ((prompt != null && !prompt.resolved) ||
          current.completedItemCount >= current.session.plannedItemCount ||
          current.receipts.values.any((receipt) =>
              receipt.kind == DurableEvidenceCommandKind.beginPrompt &&
              receipt.promptId == command.promptId)) {
        throw EvidenceConflict(
            'The previous prompt must resolve and prompt IDs cannot be reused');
      }
      _knownGlyph(command.item!);
      if (command.item!.curriculumVersion !=
          current.session.curriculumVersion) {
        throw EvidenceConflict(
            'Prompt belongs to a different curriculum snapshot');
      }
      prompt = DurablePromptState._(id: command.promptId!, item: command.item!);
    case DurableEvidenceCommandKind.hint:
      openPrompt();
      if (prompt!.hintUsed) {
        throw EvidenceConflict('The prompt already has committed hint support');
      }
      prompt = DurablePromptState._(
          id: prompt.id,
          item: prompt.item,
          hintUsed: true,
          priorIncorrect: prompt.priorIncorrect,
          resolved: false,
          attemptCount: prompt.attemptCount);
    case DurableEvidenceCommandKind.attempt:
      openPrompt();
      final support = AssistanceState(
          hintUsed: prompt!.hintUsed, priorIncorrect: prompt.priorIncorrect);
      attempt = LearningAttempt(
          id: '${current.session.id}.a.${_increment(current.attempts.length)}',
          sessionId: current.session.id,
          learnerId: current.session.learnerId,
          activity: current.session.activity,
          promptId: prompt.id,
          item: prompt.item,
          attemptNumber: _increment(prompt.attemptCount),
          sequence: _increment(current.attempts.length),
          occurredAt: command.occurredAt!,
          result: AssessmentResult.evaluate(
              correct: command.correct!, support: support));
      prompt = DurablePromptState._(
          id: prompt.id,
          item: prompt.item,
          hintUsed: prompt.hintUsed,
          priorIncorrect: prompt.priorIncorrect || !command.correct!,
          resolved: command.correct!,
          attemptCount: attempt.attemptNumber);
    case DurableEvidenceCommandKind.pause:
      active();
      status = LearningSessionStatus.paused;
    case DurableEvidenceCommandKind.interrupt:
      if (status == LearningSessionStatus.interrupted) {
        throw EvidenceConflict('The session is already interrupted');
      }
      status = LearningSessionStatus.interrupted;
    case DurableEvidenceCommandKind.resume:
      if (status != LearningSessionStatus.paused &&
          status != LearningSessionStatus.interrupted) {
        throw EvidenceConflict('Only paused/interrupted sessions resume');
      }
      status = LearningSessionStatus.active;
    case DurableEvidenceCommandKind.abandon:
      status = LearningSessionStatus.abandoned;
    case DurableEvidenceCommandKind.finish:
      active();
      if (current.completedItemCount != current.session.plannedItemCount) {
        throw EvidenceConflict(
            'All planned prompts must be resolved before completion');
      }
      completion = SessionCompletion(
          id: '${current.session.id}.done',
          sessionId: current.session.id,
          learnerId: current.session.learnerId,
          completedAt: command.completedAt!,
          plannedItemCount: current.session.plannedItemCount,
          completedItemCount: current.completedItemCount,
          attemptCount: current.attempts.length,
          incorrectCount:
              current.attempts.where((entry) => !entry.result.correct).length,
          independentCorrectCount: current.attempts
              .where((entry) => entry.result.independentlyCorrect)
              .length,
          assistedCorrectCount: current.attempts
              .where((entry) =>
                  entry.result.correct && !entry.result.independentlyCorrect)
              .length);
      status = LearningSessionStatus.completed;
  }
  final next = DurableEvidenceSession._(
      issue: current.issue,
      session: current.session.advance(status: status),
      prompt: prompt,
      attempts: [...current.attempts, if (attempt != null) attempt],
      receipts: {...current.receipts, command.id: command},
      completion: completion ?? current.completion);
  return EvidenceReduction._(
      next: next, attempt: attempt, completion: completion);
}

final class EvidenceActivitySummary {
  EvidenceActivitySummary(
      {required this.learnerId,
      required this.activity,
      this.attempts = 0,
      this.incorrect = 0,
      this.independentCorrect = 0,
      this.assistedCorrect = 0,
      this.completedSessions = 0}) {
    _learner(learnerId);
    if (activity.skill == null) {
      throw const FormatException('Exploration has no assessed summary');
    }
    for (final count in [
      attempts,
      incorrect,
      independentCorrect,
      assistedCorrect,
      completedSessions
    ]) {
      _count(count);
    }
    if (attempts != incorrect + independentCorrect + assistedCorrect ||
        completedSessions > independentCorrect + assistedCorrect) {
      throw const FormatException('Inconsistent evidence summary counts');
    }
  }
  final String learnerId;
  final LearningActivity activity;
  final int attempts,
      incorrect,
      independentCorrect,
      assistedCorrect,
      completedSessions;
  int get correct => independentCorrect + assistedCorrect;
  EvidenceActivitySummary record(EvidenceReduction result) {
    if (result.next.session.learnerId != learnerId ||
        result.next.session.activity != activity) {
      throw EvidenceConflict('Summary belongs to another learner or activity');
    }
    if (result.replayed ||
        (result.attempt == null && result.completion == null)) {
      return this;
    }
    final attempt = result.attempt;
    return EvidenceActivitySummary(
        learnerId: learnerId,
        activity: activity,
        attempts: attempt == null ? attempts : _increment(attempts),
        incorrect: attempt != null && !attempt.result.correct
            ? _increment(incorrect)
            : incorrect,
        independentCorrect:
            attempt != null && attempt.result.independentlyCorrect
                ? _increment(independentCorrect)
                : independentCorrect,
        assistedCorrect: attempt != null &&
                attempt.result.correct &&
                !attempt.result.independentlyCorrect
            ? _increment(assistedCorrect)
            : assistedCorrect,
        completedSessions: result.completion == null
            ? completedSessions
            : _increment(completedSessions));
  }

  Map<String, Object> toJson() => {
        'schemaVersion': _schema,
        'profileId': learnerId,
        'activityId': activity.id,
        'activity': activity.toJson(),
        'attempts': attempts,
        'incorrect': incorrect,
        'independentCorrect': independentCorrect,
        'assistedCorrect': assistedCorrect,
        'completedSessions': completedSessions,
      };
  factory EvidenceActivitySummary.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'profileId',
      'activityId',
      'activity',
      'attempts',
      'incorrect',
      'independentCorrect',
      'assistedCorrect',
      'completedSessions'
    });
    final activity = LearningActivity.fromJson(_object(json['activity']));
    if (json['activityId'] != activity.id) {
      throw const FormatException('Summary activity ID differs');
    }
    return EvidenceActivitySummary(
        learnerId: _string(json['profileId']),
        activity: activity,
        attempts: _integer(json['attempts']),
        incorrect: _integer(json['incorrect']),
        independentCorrect: _integer(json['independentCorrect']),
        assistedCorrect: _integer(json['assistedCorrect']),
        completedSessions: _integer(json['completedSessions']));
  }
}

final class LearnerEvidenceSummary {
  LearnerEvidenceSummary(
      {required this.learnerId,
      Iterable<EvidenceActivitySummary> activities = const [],
      Iterable<RetainedSkillProgress> progress = const [],
      AdventureDayProgress? adventure,
      LifePlayRewards? lifePlay})
      : activities = _summaryMap(learnerId, activities),
        progress = _progressMap(progress),
        adventure = adventure ?? AdventureDayProgress(),
        lifePlay = lifePlay ?? LifePlayRewards() {
    _learner(learnerId);
    for (final entry in this.adventure.completed.entries) {
      if (entry.value > (this.activities[entry.key]?.completedSessions ?? 0)) {
        throw const FormatException('Daily rewards exceed real completions');
      }
    }
    for (final skill in LearningSkill.values) {
      final retained =
          this.progress.values.where((row) => row.target.skill == skill);
      final observed =
          this.activities.values.where((row) => row.activity.skill == skill);
      int totalRetained(int Function(RetainedSkillProgress) value) =>
          retained.fold(0, (sum, row) => sum + value(row));
      int totalObserved(int Function(EvidenceActivitySummary) value) =>
          observed.fold(0, (sum, row) => sum + value(row));
      if (totalRetained((r) => r.state.independentCorrect) >
              totalObserved((r) => r.independentCorrect) ||
          totalRetained((r) => r.state.assistedCorrect) >
              totalObserved((r) => r.assistedCorrect) ||
          totalRetained((r) => r.state.incorrect) >
              totalObserved((r) => r.incorrect)) {
        throw const FormatException(
            'Retained progress exceeds observed skill totals');
      }
    }
  }
  final String learnerId;
  final Map<LearningActivityKind, EvidenceActivitySummary> activities;
  final Map<SkillTarget, RetainedSkillProgress> progress;
  final AdventureDayProgress adventure;
  final LifePlayRewards lifePlay;

  int get fidelAdventureStars => AdventureRewards({
        for (final row in activities.values)
          row.activity.kind: row.completedSessions,
      }).stars;

  LifePlayRewardSnapshot lifePlaySnapshot(LifePlayRewardBinding binding) {
    if (binding.learnerId != learnerId) {
      throw EvidenceConflict('Life play learner differs from summary');
    }
    return LifePlayRewardSnapshot(binding, lifePlay, fidelAdventureStars);
  }

  LearnerEvidenceSummary recordLifePlayMission(LifeMissionId missionId) {
    final next = lifePlay.complete(missionId, fidelAdventureStars);
    if (identical(next, lifePlay)) return this;
    return LearnerEvidenceSummary(
        learnerId: learnerId,
        activities: activities.values,
        progress: progress.values,
        adventure: adventure,
        lifePlay: next);
  }

  LearnerEvidenceSummary expireDaily(DateTime now) {
    if (adventure.day == null ||
        adventure.day == AdventureDayProgress.utcDay(now)) {
      return this;
    }
    return LearnerEvidenceSummary(
        learnerId: learnerId,
        activities: activities.values,
        progress: progress.values,
        lifePlay: lifePlay);
  }

  LearnerEvidenceSummary record(EvidenceReduction result) {
    if (result.next.session.learnerId != learnerId) {
      throw EvidenceConflict('Summary belongs to another learner');
    }
    if (result.replayed ||
        (result.attempt == null && result.completion == null)) {
      return this;
    }
    final activity = result.next.session.activity;
    final updated = (activities[activity.kind] ??
            EvidenceActivitySummary(learnerId: learnerId, activity: activity))
        .record(result);
    final nextProgress = {...progress};
    final attempt = result.attempt;
    if (attempt != null) {
      final key = SkillTarget(attempt.skill, attempt.item);
      nextProgress[key] =
          (progress[key] ?? RetainedSkillProgress(target: key)).record(attempt);
    }
    return LearnerEvidenceSummary(
        learnerId: learnerId,
        adventure: result.completion == null
            ? adventure
            : adventure.record(result.completion!, activity),
        progress: nextProgress.values,
        lifePlay: lifePlay,
        activities: [
          ...activities.values
              .where((entry) => entry.activity.kind != activity.kind),
          updated,
        ]);
  }

  Map<String, Object> toJson() => {
        'schemaVersion': lifePlay.stars == 0 ? '3' : '4',
        'profileId': learnerId,
        if (lifePlay.stars != 0) 'lifePlay': lifePlay.toJson(),
        'adventure': adventure.toJson(),
        'progress': progress.values.map((p) => p.toJson()).toList(),
        'activities': [
          for (final kind in LearningActivityKind.values)
            if (activities.containsKey(kind)) activities[kind]!.toJson(),
        ],
      };
  factory LearnerEvidenceSummary.fromJson(Map<String, Object?> json) {
    final version = json['schemaVersion'];
    final legacy = version == '1';
    final keys = {
      'schemaVersion',
      'profileId',
      'activities',
      if (!legacy) 'progress',
      if (version == '3' || version == '4') 'adventure',
      if (version == '4') 'lifePlay'
    };
    if (!{'1', '2', '3', '4'}.contains(version) ||
        json.length != keys.length ||
        !json.keys.every(keys.contains)) {
      throw const FormatException('Unsupported learner summary');
    }
    return LearnerEvidenceSummary(
        learnerId: _string(json['profileId']),
        lifePlay: version == '4'
            ? LifePlayRewards.fromJson(_object(json['lifePlay']))
            : null,
        adventure: version == '3' || version == '4'
            ? AdventureDayProgress.fromJson(_object(json['adventure']))
            : null,
        progress: legacy
            ? const []
            : _list(json['progress'])
                .map((v) => RetainedSkillProgress.fromJson(_object(v))),
        activities: _list(json['activities'])
            .map((value) => EvidenceActivitySummary.fromJson(_object(value))));
  }
}

Map<SkillTarget, RetainedSkillProgress> _progressMap(
    Iterable<RetainedSkillProgress> rows) {
  final result = <SkillTarget, RetainedSkillProgress>{};
  for (final row in rows) {
    RetainedSkillProgress.fromJson(row.toJson());
    _knownGlyph(row.target.item);
    if (result.containsKey(row.target)) {
      throw const FormatException('Duplicate retained target');
    }
    result[row.target] = row;
  }
  return Map.unmodifiable(result);
}

Map<LearningActivityKind, EvidenceActivitySummary> _summaryMap(
    String learnerId, Iterable<EvidenceActivitySummary> values) {
  final result = <LearningActivityKind, EvidenceActivitySummary>{};
  for (final entry in values) {
    if (entry.learnerId != learnerId ||
        result.containsKey(entry.activity.kind)) {
      throw const FormatException('Duplicate or mismatched activity summary');
    }
    result[entry.activity.kind] = entry;
  }
  return Map.unmodifiable(result);
}

void _keys(Map<String, Object?> json, Set<String> keys) {
  if (json['schemaVersion'] is! String ||
      json['schemaVersion'] != _schema ||
      json.length != keys.length ||
      !json.keys.every(keys.contains)) {
    throw const FormatException('Unsupported durable evidence record');
  }
}

String _string(Object? value) => value is String
    ? value
    : (throw const FormatException('Expected durable evidence string'));
bool _boolean(Object? value) => value is bool
    ? value
    : (throw const FormatException('Expected durable evidence boolean'));
Map<String, Object?> _object(Object? value) {
  if (value is! Map || !value.keys.every((key) => key is String)) {
    throw const FormatException('Expected durable evidence object');
  }
  return Map<String, Object?>.from(value);
}

List<Object?> _list(Object? value) => value is List
    ? List<Object?>.from(value)
    : (throw const FormatException('Expected durable evidence list'));
void _count(int value, {int minimum = 0}) {
  if (value < minimum || value > _maximumInteger) {
    throw const FormatException('Invalid durable evidence counter');
  }
}

int _integer(Object? value, {int minimum = 0, int maximum = _maximumInteger}) {
  if (value is! num ||
      !value.isFinite ||
      value < minimum ||
      value > maximum ||
      value.truncateToDouble() != value) {
    throw const FormatException('Invalid durable evidence integer');
  }
  return value.toInt();
}

int _increment(int value) {
  _count(value);
  final next = value + 1;
  _count(next);
  return next;
}

void _nonce(String nonce) {
  if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(nonce)) {
    throw const FormatException('Invalid database incarnation');
  }
}

void _learner(String id) {
  if (!RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(id)) {
    throw const FormatException('Invalid learner identity');
  }
}

void _sessionId(String id) {
  final match = RegExp(r'^e\.([0-9a-f]{32})\.([1-9][0-9]*)$').firstMatch(id);
  if (match == null || id.length > 128) {
    throw const FormatException('Invalid issued session identity');
  }
  final ordinal = num.tryParse(match[2]!);
  _integer(ordinal, minimum: 1);
}

DateTime _utc(DateTime value) {
  if (!value.isUtc) throw const FormatException('Evidence clock must be UTC');
  return _time(value.millisecondsSinceEpoch);
}

DateTime _time(Object? value) => DateTime.fromMillisecondsSinceEpoch(
    _integer(value, minimum: -_maximumTimestamp, maximum: _maximumTimestamp),
    isUtc: true);
DateTime _expiry(DateTime startedAt) => _time(
    startedAt.millisecondsSinceEpoch + evidenceDetailRetention.inMilliseconds);
void _requireLive(DateTime startedAt, DateTime now) {
  if (!_utc(now).isBefore(_expiry(startedAt))) throw EvidenceExpired();
}

FidelGlyphDefinition _knownGlyph(CurriculumItemReference reference) {
  final resolved = VersionedFidelCatalog.current.resolve(reference);
  if (resolved is! FidelGlyphDefinition) {
    throw const FormatException('Unknown assessed curriculum glyph');
  }
  return resolved;
}

bool _sameJson(Object? first, Object? second) {
  if (first is Map && second is Map) {
    return first.length == second.length &&
        first.keys.every((key) =>
            second.containsKey(key) && _sameJson(first[key], second[key]));
  }
  if (first is List && second is List) {
    return first.length == second.length &&
        List.generate(first.length, (index) => index)
            .every((index) => _sameJson(first[index], second[index]));
  }
  return first == second;
}
