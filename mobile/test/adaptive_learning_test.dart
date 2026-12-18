import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/games/framework/seeded_game_random.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/progress/adaptive_plan.dart';
import 'package:fidel_kids/core/progress/skill_mastery.dart';
import 'package:flutter_test/flutter_test.dart';

final start = DateTime.utc(2026, 12, 1);
final matching =
    SkillTarget(LearningSkill.visualMatching, gameGlyphReference('ሀ'));
final train = SkillTarget(LearningSkill.familyOrderSequencing, matching.item);
final other =
    SkillTarget(LearningSkill.visualMatching, gameGlyphReference('ለ'));

LearningAttempt attempt(int number,
    {SkillTarget? target,
    String learner = 'learner',
    String session = 'session',
    String? prompt,
    DateTime? at,
    bool correct = true,
    bool hint = false,
    bool retry = false,
    int attemptNumber = 1}) {
  final key = target ?? matching;
  final kind = switch (key.skill) {
    LearningSkill.visualMatching => LearningActivityKind.detective,
    LearningSkill.familyOrderSequencing => LearningActivityKind.familyTrain,
    LearningSkill.wordTileSequencing => LearningActivityKind.wordBuilder,
  };
  return LearningAttempt(
    id: 'attempt.$number',
    sessionId: session,
    learnerId: learner,
    activity: LearningActivity(kind),
    promptId: prompt ?? 'prompt.$number',
    item: key.item,
    attemptNumber: attemptNumber,
    sequence: number,
    occurredAt: at ?? start,
    result: AssessmentResult.evaluate(
      correct: correct,
      support: AssistanceState(hintUsed: hint, priorIncorrect: retry),
    ),
  );
}

Map<SkillTarget, SkillMastery> project(List<LearningAttempt> attempts,
        {DateTime? now, List<SkillTarget>? targets}) =>
    const SkillMasteryProjector().project(
      learnerId: 'learner',
      targets: targets ?? [matching, train, other],
      attempts: attempts,
      now: now ?? start.add(const Duration(days: 20)),
    );

List<LearningAttempt> spaced({SkillTarget? target}) => [
      attempt(1, target: target),
      attempt(2,
          target: target,
          session: 'later',
          at: start.add(const Duration(days: 1))),
      attempt(3,
          target: target,
          session: 'last',
          at: start.add(const Duration(days: 4))),
    ];

AdaptivePlan plan(List<LearningAttempt> attempts,
        {List<AdaptiveTarget>? candidates,
        AgeBand age = AgeBand.toddler,
        DateTime? now}) =>
    AdaptivePlanner(
            clock: () => now ?? start.add(const Duration(days: 20)),
            random: SeededGameRandom(42))
        .build(
            learnerId: 'learner',
            ageBand: age,
            candidates:
                candidates ?? [AdaptiveTarget(matching), AdaptiveTarget(other)],
            attempts: attempts);

void main() {
  test('empty histories are unseen and produce bounded new recommendations',
      () {
    expect(project([])[matching]!.confidence, SkillConfidence.unseen);
    final result = plan([]);
    expect(result.choices, 2);
    expect(result.recommendations.length, 2);
    expect(
        result.recommendations
            .every((r) => r.reason == AdaptiveReason.newTarget),
        isTrue);
    expect(() => result.recommendations.clear(), throwsUnsupportedError);
    expect(() => project([]).clear(), throwsUnsupportedError);
    expect(plan([], candidates: []).recommendations, isEmpty);
  });

  test('three consecutive same-session matches remain provisional', () {
    final state = project([attempt(1), attempt(2), attempt(3)])[matching]!;
    expect(state.independentCorrect, 3);
    expect(state.confidence, SkillConfidence.provisional);
    expect(state.reviewStage, 1);
    expect(state.dueAt, start.add(const Duration(days: 1)));
  });

  test('due independent cross-session answers advance spaced evidence', () {
    final state = project(spaced())[matching]!;
    expect(state.confidence, SkillConfidence.spacedEvidence);
    expect(state.dueAt, start.add(const Duration(days: 11)));
    expect(state.independentCorrect, 3);
  });

  test('early sessions cannot advance spacing or postpone due review', () {
    final state = project([
      attempt(1),
      attempt(2, session: 'early', at: start.add(const Duration(hours: 23)))
    ])[matching]!;
    expect(state.reviewStage, 1);
    expect(state.dueAt, start.add(const Duration(days: 1)));
  });

  test('a long session cannot replace cross-session review', () {
    final state = project([
      attempt(1),
      attempt(2, at: start.add(const Duration(days: 2))),
      attempt(3, at: start.add(const Duration(days: 8)))
    ])[matching]!;
    expect(state.reviewStage, 1);
    expect(state.confidence, SkillConfidence.provisional);
  });

  test('all assistance kinds and unflagged retries cannot advance mastery', () {
    for (final assisted in [
      attempt(4, hint: true),
      attempt(4, retry: true),
      attempt(4, hint: true, retry: true),
      attempt(4, attemptNumber: 2)
    ]) {
      final state = project([attempt(1), attempt(2), assisted])[matching]!;
      expect(state.independentCorrect, 2);
      expect(state.assistedCorrect, 1);
      expect(state.independentStreak, 0);
      expect(state.reviewStage, 0);
      expect(state.dueAt, start.add(const Duration(minutes: 10)));
    }
  });

  test('recovery preserves cumulative observations and resumes conservatively',
      () {
    final history = [
      ...spaced(),
      attempt(4, correct: false, at: start.add(const Duration(days: 12)))
    ];
    final state = project(history)[matching]!;
    expect(state.independentCorrect, 3);
    expect(state.incorrect, 1);
    expect(state.reviewStage, 0);
    expect(state.confidence, SkillConfidence.developing);
    final recovered = project([
      ...history,
      attempt(5, session: 'recovery', at: start.add(const Duration(days: 13)))
    ])[matching]!;
    expect(recovered.attempts, 5);
    expect(recovered.incorrect, 1);
    expect(recovered.reviewStage, 1);
    expect(recovered.supportNeeded, 0);
  });

  test('skills, learners and content versions never transfer confidence', () {
    const revised = CurriculumItemReference(
        curriculumVersion: 'next.1',
        kind: CurriculumItemKind.glyph,
        itemId: 'fidel.glyph.u1200');
    final history = [
      ...spaced(),
      attempt(5, target: SkillTarget(LearningSkill.visualMatching, revised)),
      attempt(6, learner: 'another', target: other)
    ];
    final states = project(history);
    expect(states[matching]!.confidence, SkillConfidence.spacedEvidence);
    expect(states[train]!.attempts, 0);
    expect(states[other]!.attempts, 0);
  });

  test('future observations are excluded and local clocks rejected', () {
    expect(
        project([attempt(1, at: start.add(const Duration(days: 30)))])[
                matching]!
            .attempts,
        0);
    expect(() => project([], now: DateTime(2026)), throwsArgumentError);
  });

  test('replay is idempotent, input order irrelevant, conflicting IDs rejected',
      () {
    final history = spaced();
    final state = project([...history.reversed, history.first])[matching]!;
    expect(state.attempts, 3);
    expect(state.reviewStage, 3);
    expect(() => project([attempt(1), attempt(1, correct: false)]),
        throwsStateError);
  });

  test('same-prompt successes cannot build a provisional streak', () {
    final state = project(
        [for (var i = 1; i <= 3; i++) attempt(i, prompt: 'same')])[matching]!;
    expect(state.independentStreak, 1);
    expect(state.confidence, SkillConfidence.developing);
  });

  test('incorrect prompt remains assisted even with missing retry flag', () {
    final state = project([
      attempt(1, prompt: 'same', correct: false),
      attempt(2, prompt: 'same')
    ])[matching]!;
    expect(state.independentCorrect, 0);
    expect(state.assistedCorrect, 1);
    expect(state.supportNeeded, 1);
  });

  test('hint recommendation counts distinct struggling prompts and resets', () {
    final history = [attempt(1, correct: false), attempt(2, correct: false)];
    final recommendation = plan(history).recommendations.first;
    expect(recommendation.target, matching);
    expect(recommendation.reason, AdaptiveReason.recovery);
    expect(recommendation.support, AdaptiveSupport.offerHint);
    expect(
        project([
          ...history,
          attempt(3,
              session: 'recovery', at: start.add(const Duration(days: 1)))
        ])[matching]!
            .supportNeeded,
        0);
    expect(
        project([
          attempt(1, prompt: 'same', correct: false),
          attempt(2, prompt: 'same', correct: false)
        ])[matching]!
            .supportNeeded,
        1);
  });

  test('different histories produce new, review and recovery reasons', () {
    expect(plan([attempt(1)]).recommendations.first.reason,
        AdaptiveReason.dueReview);
    expect(plan([attempt(1, correct: false)]).recommendations.first.reason,
        AdaptiveReason.recovery);
    expect(plan([]).recommendations.first.reason, AdaptiveReason.newTarget);
    expect(
        plan([attempt(1)], now: start)
            .recommendations
            .any((r) => r.target == matching),
        isFalse);
  });

  test('review/new balance preserves one new slot for every age', () {
    final targets = ['ሀ', 'ለ', 'ሐ', 'መ', 'ሠ', 'ረ', 'ሰ', 'ሸ', 'ቀ']
        .map((g) =>
            SkillTarget(LearningSkill.visualMatching, gameGlyphReference(g)))
        .toList();
    final history = [
      for (var i = 0; i < 8; i++) attempt(i + 1, target: targets[i])
    ];
    for (final age in AgeBand.values) {
      final result = plan(history,
          candidates: targets.map(AdaptiveTarget.new).toList(), age: age);
      expect(result.recommendations.length, MatchingDefaults(age).length);
      expect(result.choices, MatchingDefaults(age).choices);
      expect(
          result.recommendations
              .where((r) => r.reason == AdaptiveReason.newTarget)
              .length,
          1);
      expect(result.recommendations.map((r) => r.target).toSet().length,
          result.recommendations.length);
    }
  });

  test(
      'explicit prerequisites require spaced evidence, never provisional streak',
      () {
    final candidates = [
      AdaptiveTarget(matching),
      AdaptiveTarget(train, prerequisites: [matching])
    ];
    expect(
        plan([attempt(1), attempt(2), attempt(3)], candidates: candidates)
            .recommendations
            .any((r) => r.target == train),
        isFalse);
    expect(
        plan(spaced(), candidates: candidates)
            .recommendations
            .any((r) => r.target == train),
        isTrue);
    expect(
        plan([], candidates: candidates)
            .recommendations
            .any((r) => r.target == train),
        isFalse);
  });

  test('invalid dependency graphs fail explicitly', () {
    expect(() => AdaptiveTarget(matching, prerequisites: [matching]),
        throwsArgumentError);
    expect(
        () => plan([], candidates: [
              AdaptiveTarget(train, prerequisites: [matching])
            ]),
        throwsArgumentError);
    expect(
        () => plan([], candidates: [
              AdaptiveTarget(train, prerequisites: [matching]),
              AdaptiveTarget(matching, prerequisites: [train])
            ]),
        throwsArgumentError);
    expect(
        () => plan([],
            candidates: [AdaptiveTarget(matching), AdaptiveTarget(matching)]),
        throwsArgumentError);
  });

  test('injected seed and canonical candidates produce identical plans', () {
    final candidates = [
      AdaptiveTarget(matching),
      AdaptiveTarget(train),
      AdaptiveTarget(other)
    ];
    final first = plan([], candidates: candidates);
    final second = plan([], candidates: candidates.reversed.toList());
    expect(first.recommendations.map((r) => r.target),
        second.recommendations.map((r) => r.target));
    expect(first.generatedAt, start.add(const Duration(days: 20)));
    expect(first.rulesVersion, adaptiveRulesVersion);
  });
}
