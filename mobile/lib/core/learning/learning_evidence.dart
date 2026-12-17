import '../curriculum/curriculum_reference.dart';

/// Structural model version, not an educational approval or a mastery rule.
const learningEvidenceSchemaVersion = '1';

enum LearningSkill {
  visualMatching,
  familyOrderSequencing,
  wordTileSequencing,
}

enum LearningActivityKind {
  detective,
  personalizedPractice,
  familyTrain,
  wordBuilder,
  exploration,
}

/// These categories describe the existing visible tasks. Word Builder copies
/// visible letter tiles; its result does not establish reading or spelling.
final class LearningActivity {
  const LearningActivity(this.kind);
  final LearningActivityKind kind;
  static const rulesVersion = '1';

  String get id => 'fidel.${kind.name}';
  LearningSkill? get skill => switch (kind) {
        LearningActivityKind.detective ||
        LearningActivityKind.personalizedPractice =>
          LearningSkill.visualMatching,
        LearningActivityKind.familyTrain => LearningSkill.familyOrderSequencing,
        LearningActivityKind.wordBuilder => LearningSkill.wordTileSequencing,
        LearningActivityKind.exploration => null,
      };

  Map<String, Object> toJson() => {
        'schemaVersion': learningEvidenceSchemaVersion,
        'id': id,
        'kind': kind.name,
        'rulesVersion': rulesVersion,
      };

  factory LearningActivity.fromJson(Map<String, Object?> json) {
    _keys(json, {'schemaVersion', 'id', 'kind', 'rulesVersion'});
    final kind = _enum(LearningActivityKind.values, json['kind']);
    final activity = LearningActivity(kind);
    if (json['id'] != activity.id ||
        json['rulesVersion'] is! String ||
        json['rulesVersion'] != rulesVersion) {
      throw const FormatException('Unsupported learning activity');
    }
    return activity;
  }

  @override
  bool operator ==(Object other) =>
      other is LearningActivity && kind == other.kind;
  @override
  int get hashCode => kind.hashCode;
}

/// Support categories, without a pedagogic ranking between hints and retries.
enum AssistanceLevel { none, hint, retry, hintAndRetry }

final class AssistanceState {
  const AssistanceState({this.hintUsed = false, this.priorIncorrect = false});
  final bool hintUsed;
  final bool priorIncorrect;

  AssistanceLevel get level => switch ((hintUsed, priorIncorrect)) {
        (false, false) => AssistanceLevel.none,
        (true, false) => AssistanceLevel.hint,
        (false, true) => AssistanceLevel.retry,
        (true, true) => AssistanceLevel.hintAndRetry,
      };
  AssistanceState afterHint() =>
      AssistanceState(hintUsed: true, priorIncorrect: priorIncorrect);
  AssistanceState afterIncorrect() =>
      AssistanceState(hintUsed: hintUsed, priorIncorrect: true);
}

/// Classification of an observed task result, never an ability judgment.
final class AssessmentResult {
  const AssessmentResult._(this.correct, this.assistance);
  final bool correct;
  final AssistanceLevel assistance;
  bool get independentlyCorrect =>
      correct && assistance == AssistanceLevel.none;

  factory AssessmentResult.evaluate({
    required bool correct,
    required AssistanceState support,
  }) =>
      AssessmentResult._(correct, support.level);

  Map<String, Object> toJson() => {
        'schemaVersion': learningEvidenceSchemaVersion,
        'correct': correct,
        'assistance': assistance.name,
      };

  factory AssessmentResult.fromJson(Map<String, Object?> json) {
    _keys(json, {'schemaVersion', 'correct', 'assistance'});
    if (json['correct'] is! bool) throw const FormatException('Invalid result');
    return AssessmentResult._(json['correct'] as bool,
        _enum(AssistanceLevel.values, json['assistance']));
  }

  @override
  bool operator ==(Object other) =>
      other is AssessmentResult &&
      correct == other.correct &&
      assistance == other.assistance;
  @override
  int get hashCode => Object.hash(correct, assistance);
}

enum LearningSessionStatus { active, paused, interrupted, completed, abandoned }

final class LearningSession {
  LearningSession({
    required this.id,
    required this.learnerId,
    required this.activity,
    required this.curriculumVersion,
    required DateTime startedAt,
    required this.plannedItemCount,
    this.status = LearningSessionStatus.active,
    this.revision = 0,
  }) : startedAt = _canonicalUtc(startedAt) {
    _id(id);
    _learner(learnerId);
    if (!RegExp(r'^[a-z0-9]+(?:[._-][a-z0-9]+)*$')
        .hasMatch(curriculumVersion)) {
      throw const FormatException('Invalid curriculum snapshot version');
    }
    _utc(startedAt);
    _number(plannedItemCount, minimum: 1);
    _number(revision);
    if (activity.skill == null) {
      throw const FormatException('Exploration is not an assessed session');
    }
  }

  final String id;
  final String learnerId;
  final LearningActivity activity;
  final String curriculumVersion;
  final DateTime startedAt;
  final int plannedItemCount;
  final LearningSessionStatus status;
  final int revision;
  bool get terminal =>
      status == LearningSessionStatus.completed ||
      status == LearningSessionStatus.abandoned;

  LearningSession advance({LearningSessionStatus? status}) => LearningSession(
        id: id,
        learnerId: learnerId,
        activity: activity,
        curriculumVersion: curriculumVersion,
        startedAt: startedAt,
        plannedItemCount: plannedItemCount,
        status: status ?? this.status,
        revision: revision + 1,
      );

  Map<String, Object> toJson() => {
        'schemaVersion': learningEvidenceSchemaVersion,
        'id': id,
        'learnerId': learnerId,
        'activity': activity.toJson(),
        'curriculumVersion': curriculumVersion,
        'startedAtMs': startedAt.millisecondsSinceEpoch,
        'plannedItemCount': plannedItemCount,
        'status': status.name,
        'revision': revision,
      };

  factory LearningSession.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'id',
      'learnerId',
      'activity',
      'curriculumVersion',
      'startedAtMs',
      'plannedItemCount',
      'status',
      'revision'
    });
    return LearningSession(
      id: _string(json['id']),
      learnerId: _string(json['learnerId']),
      activity: LearningActivity.fromJson(_object(json['activity'])),
      curriculumVersion: _string(json['curriculumVersion']),
      startedAt: _time(json['startedAtMs']),
      plannedItemCount: _integer(json['plannedItemCount'], minimum: 1),
      status: _enum(LearningSessionStatus.values, json['status']),
      revision: _integer(json['revision']),
    );
  }
}

/// Contains an assessed outcome and stable references, never raw selected
/// answers, free text, recordings, or pointer/gesture payloads.
final class LearningAttempt {
  LearningAttempt({
    required this.id,
    required this.sessionId,
    required this.learnerId,
    required this.activity,
    required this.promptId,
    required this.item,
    required this.attemptNumber,
    required this.sequence,
    required DateTime occurredAt,
    required this.result,
  }) : occurredAt = _canonicalUtc(occurredAt) {
    for (final value in [id, sessionId, promptId]) {
      _id(value);
    }
    _learner(learnerId);
    item.validate();
    if (item.kind != CurriculumItemKind.glyph) {
      throw const FormatException('Current assessed tasks require glyph items');
    }
    _number(attemptNumber, minimum: 1);
    _number(sequence, minimum: 1);
    _utc(occurredAt);
    if (activity.skill == null) {
      throw const FormatException(
          'Exploration cannot produce learning attempts');
    }
  }

  final String id, sessionId, learnerId, promptId;
  final LearningActivity activity;
  final CurriculumItemReference item;
  final int attemptNumber, sequence;
  final DateTime occurredAt;
  final AssessmentResult result;
  LearningSkill get skill => activity.skill!;

  bool sameEvidence(LearningAttempt other) =>
      id == other.id &&
      sessionId == other.sessionId &&
      learnerId == other.learnerId &&
      activity == other.activity &&
      promptId == other.promptId &&
      item == other.item &&
      attemptNumber == other.attemptNumber &&
      sequence == other.sequence &&
      occurredAt == other.occurredAt &&
      result == other.result;

  Map<String, Object> toJson() => {
        'schemaVersion': learningEvidenceSchemaVersion,
        'id': id,
        'sessionId': sessionId,
        'learnerId': learnerId,
        'activity': activity.toJson(),
        'skill': skill.name,
        'promptId': promptId,
        'item': item.toJson(),
        'attemptNumber': attemptNumber,
        'sequence': sequence,
        'occurredAtMs': occurredAt.millisecondsSinceEpoch,
        'result': result.toJson(),
      };

  factory LearningAttempt.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'id',
      'sessionId',
      'learnerId',
      'activity',
      'skill',
      'promptId',
      'item',
      'attemptNumber',
      'sequence',
      'occurredAtMs',
      'result'
    });
    final attempt = LearningAttempt(
      id: _string(json['id']),
      sessionId: _string(json['sessionId']),
      learnerId: _string(json['learnerId']),
      activity: LearningActivity.fromJson(_object(json['activity'])),
      promptId: _string(json['promptId']),
      item: CurriculumItemReference.fromJson(_object(json['item'])),
      attemptNumber: _integer(json['attemptNumber'], minimum: 1),
      sequence: _integer(json['sequence'], minimum: 1),
      occurredAt: _time(json['occurredAtMs']),
      result: AssessmentResult.fromJson(_object(json['result'])),
    );
    if (json['skill'] != attempt.skill.name) {
      throw const FormatException('Activity and observed skill differ');
    }
    return attempt;
  }
}

final class SessionCompletion {
  SessionCompletion({
    required this.id,
    required this.sessionId,
    required this.learnerId,
    required DateTime completedAt,
    required this.plannedItemCount,
    required this.completedItemCount,
    required this.attemptCount,
    required this.incorrectCount,
    required this.independentCorrectCount,
    required this.assistedCorrectCount,
  }) : completedAt = _canonicalUtc(completedAt) {
    _id(id);
    _id(sessionId);
    _learner(learnerId);
    _utc(completedAt);
    _number(plannedItemCount, minimum: 1);
    for (final count in [
      completedItemCount,
      attemptCount,
      incorrectCount,
      independentCorrectCount,
      assistedCorrectCount
    ]) {
      _number(count);
    }
    if (completedItemCount != plannedItemCount ||
        independentCorrectCount + assistedCorrectCount != completedItemCount ||
        incorrectCount + completedItemCount != attemptCount) {
      throw const FormatException('Inconsistent session completion counts');
    }
  }

  final String id, sessionId, learnerId;
  final DateTime completedAt;
  final int plannedItemCount,
      completedItemCount,
      attemptCount,
      incorrectCount,
      independentCorrectCount,
      assistedCorrectCount;

  Map<String, Object> toJson() => {
        'schemaVersion': learningEvidenceSchemaVersion,
        'id': id,
        'sessionId': sessionId,
        'learnerId': learnerId,
        'completedAtMs': completedAt.millisecondsSinceEpoch,
        'plannedItemCount': plannedItemCount,
        'completedItemCount': completedItemCount,
        'attemptCount': attemptCount,
        'incorrectCount': incorrectCount,
        'independentCorrectCount': independentCorrectCount,
        'assistedCorrectCount': assistedCorrectCount,
      };

  factory SessionCompletion.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'id',
      'sessionId',
      'learnerId',
      'completedAtMs',
      'plannedItemCount',
      'completedItemCount',
      'attemptCount',
      'incorrectCount',
      'independentCorrectCount',
      'assistedCorrectCount'
    });
    return SessionCompletion(
      id: _string(json['id']),
      sessionId: _string(json['sessionId']),
      learnerId: _string(json['learnerId']),
      completedAt: _time(json['completedAtMs']),
      plannedItemCount: _integer(json['plannedItemCount'], minimum: 1),
      completedItemCount: _integer(json['completedItemCount']),
      attemptCount: _integer(json['attemptCount']),
      incorrectCount: _integer(json['incorrectCount']),
      independentCorrectCount: _integer(json['independentCorrectCount']),
      assistedCorrectCount: _integer(json['assistedCorrectCount']),
    );
  }
}

void _keys(Map<String, Object?> json, Set<String> keys) {
  if (json['schemaVersion'] is! String ||
      json['schemaVersion'] != learningEvidenceSchemaVersion ||
      json.length != keys.length ||
      !json.keys.every(keys.contains)) {
    throw const FormatException(
        'Invalid or unsupported learning evidence schema');
  }
}

T _enum<T extends Enum>(List<T> values, Object? value) =>
    values.where((entry) => entry.name == value).firstOrNull ??
    (throw const FormatException('Unknown learning evidence value'));
Map<String, Object?> _object(Object? value) {
  if (value is! Map || !value.keys.every((key) => key is String)) {
    throw const FormatException('Invalid learning evidence object');
  }
  return Map<String, Object?>.from(value);
}

String _string(Object? value) => value is String
    ? value
    : (throw const FormatException('Invalid learning evidence string'));
int _integer(Object? value, {int minimum = 0}) {
  return _wireInteger(value, minimum: minimum, maximum: 9007199254740991);
}

int _wireInteger(Object? value, {required int minimum, required int maximum}) {
  if (value is! num ||
      !value.isFinite ||
      value < minimum ||
      value > maximum ||
      value.truncateToDouble() != value) {
    throw const FormatException('Invalid integral evidence number');
  }
  return value.toInt();
}

void _number(int value, {int minimum = 0}) {
  if (value < minimum || value > 9007199254740991) {
    throw const FormatException(
        'Evidence integer is outside the supported range');
  }
}

void _id(String value) {
  if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._:-]{0,127}$').hasMatch(value)) {
    throw const FormatException('Invalid learning evidence identifier');
  }
}

void validateLearningEvidenceId(String value) => _id(value);
void _learner(String value) {
  if (!RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(value)) {
    throw const FormatException('Invalid bound learner identifier');
  }
}

void _utc(DateTime value) {
  if (!value.isUtc) {
    throw const FormatException('Evidence timestamps must be UTC');
  }
}

DateTime _canonicalUtc(DateTime value) {
  _utc(value);
  return DateTime.fromMillisecondsSinceEpoch(value.millisecondsSinceEpoch,
      isUtc: true);
}

DateTime _time(Object? value) {
  final milliseconds = _wireInteger(value,
      minimum: -8640000000000000, maximum: 8640000000000000);
  return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
}
