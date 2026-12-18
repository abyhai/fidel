import '../curriculum/curriculum_reference.dart';
import '../learning/learning_evidence.dart';
import 'skill_mastery.dart';

/// Constant-size summary per observed target, never an answer/session log.
/// The two cursors prevent same-session review and same-prompt hint inflation.
final class RetainedSkillProgress {
  RetainedSkillProgress({
    required this.target,
    this.state = const SkillMastery(),
    this.reviewSession,
    this.supportPrompt,
  });

  final SkillTarget target;
  final SkillMastery state;
  final String? reviewSession, supportPrompt;

  RetainedSkillProgress record(LearningAttempt attempt) {
    if (SkillTarget(attempt.skill, attempt.item) != target) {
      throw StateError('Progress target differs');
    }
    final independent =
        attempt.result.independentlyCorrect && attempt.attemptNumber == 1;
    final now = state.lastObservedAt != null &&
            attempt.occurredAt.isBefore(state.lastObservedAt!)
        ? state.lastObservedAt!
        : attempt.occurredAt;
    var stage = state.reviewStage;
    var due = state.dueAt;
    var session = reviewSession;
    final prompt = '${attempt.sessionId}:${attempt.promptId}';
    var support = state.supportNeeded;
    if (!independent) {
      stage = 0;
      due = now.add(const Duration(minutes: 10));
      if (supportPrompt != prompt) support++;
    } else {
      support = 0;
      if (session != attempt.sessionId && (due == null || !now.isBefore(due))) {
        stage = (stage + 1).clamp(1, 5);
        due = now.add(Duration(days: [1, 3, 7, 14, 30][stage - 1]));
        session = attempt.sessionId;
      }
    }
    final next = RetainedSkillProgress(
      target: target,
      state: SkillMastery(
        independentCorrect: state.independentCorrect + (independent ? 1 : 0),
        assistedCorrect: state.assistedCorrect +
            (attempt.result.correct && !independent ? 1 : 0),
        incorrect: state.incorrect + (!attempt.result.correct ? 1 : 0),
        independentStreak: independent ? state.independentStreak + 1 : 0,
        reviewStage: stage,
        supportNeeded: support,
        lastObservedAt: now,
        dueAt: due,
      ),
      reviewSession: session,
      supportPrompt: independent ? null : prompt,
    );
    // Reject arithmetic overflow before the owning transaction commits.
    RetainedSkillProgress.fromJson(next.toJson());
    return next;
  }

  Map<String, Object?> toJson() => {
        'schemaVersion': '1',
        'rulesVersion': adaptiveRulesVersion,
        'skill': target.skill.name,
        'item': target.item.toJson(),
        'independentCorrect': state.independentCorrect,
        'assistedCorrect': state.assistedCorrect,
        'incorrect': state.incorrect,
        'streak': state.independentStreak,
        'stage': state.reviewStage,
        'support': state.supportNeeded,
        'observedMs': state.lastObservedAt?.millisecondsSinceEpoch,
        'dueMs': state.dueAt?.millisecondsSinceEpoch,
        'reviewSession': reviewSession,
        'supportPrompt': supportPrompt,
      };

  factory RetainedSkillProgress.fromJson(Map<String, Object?> json) {
    const keys = {
      'schemaVersion',
      'rulesVersion',
      'skill',
      'item',
      'independentCorrect',
      'assistedCorrect',
      'incorrect',
      'streak',
      'stage',
      'support',
      'observedMs',
      'dueMs',
      'reviewSession',
      'supportPrompt'
    };
    if (json.length != keys.length ||
        !json.keys.every(keys.contains) ||
        json['schemaVersion'] != '1' ||
        json['rulesVersion'] != adaptiveRulesVersion) {
      throw const FormatException('Unsupported retained progress');
    }
    int count(String key, [int max = 9007199254740991]) {
      final value = json[key];
      if (value is! num ||
          !value.isFinite ||
          value < 0 ||
          value > max ||
          value.truncateToDouble() != value) {
        throw const FormatException('Invalid retained counter');
      }
      return value.toInt();
    }

    DateTime? time(String key) => json[key] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(count(key, 8640000000000000),
            isUtc: true);
    String? cursor(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! String ||
          value.isEmpty ||
          value.length > 257 ||
          !RegExp(r'^[a-zA-Z0-9._:-]+$').hasMatch(value)) {
        throw const FormatException('Invalid retained cursor');
      }
      return value;
    }

    final skill =
        LearningSkill.values.where((s) => s.name == json['skill']).firstOrNull;
    if (skill == null || json['item'] is! Map) {
      throw const FormatException('Invalid retained target');
    }
    final item = CurriculumItemReference.fromJson(
        Map<String, Object?>.from(json['item'] as Map));
    if (item.kind != CurriculumItemKind.glyph) {
      throw const FormatException('Unsupported retained target');
    }
    final state = SkillMastery(
      independentCorrect: count('independentCorrect'),
      assistedCorrect: count('assistedCorrect'),
      incorrect: count('incorrect'),
      independentStreak: count('streak'),
      reviewStage: count('stage', 5),
      supportNeeded: count('support'),
      lastObservedAt: time('observedMs'),
      dueAt: time('dueMs'),
    );
    final session = cursor('reviewSession');
    final prompt = cursor('supportPrompt');
    if (state.attempts > 9007199254740991 ||
        state.independentStreak > state.independentCorrect ||
        state.supportNeeded > state.assistedCorrect + state.incorrect ||
        (state.attempts > 0 &&
            (state.lastObservedAt == null || state.dueAt == null)) ||
        (state.reviewStage > 0 &&
            (session == null ||
                state.independentCorrect < state.reviewStage)) ||
        (state.dueAt != null &&
            state.lastObservedAt != null &&
            state.reviewStage == 0 &&
            state.dueAt!.isBefore(state.lastObservedAt!))) {
      throw const FormatException('Inconsistent retained progress');
    }
    return RetainedSkillProgress(
        target: SkillTarget(skill, item),
        state: state,
        reviewSession: session,
        supportPrompt: prompt);
  }
}
