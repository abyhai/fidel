import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';

const evidenceItem = CurriculumItemReference(
    curriculumVersion: 'fidel-core-1',
    kind: CurriculumItemKind.glyph,
    itemId: 'fidel.glyph.u1200');
const otherEvidenceItem = CurriculumItemReference(
    curriculumVersion: 'fidel-core-1',
    kind: CurriculumItemKind.glyph,
    itemId: 'fidel.glyph.u1201');
const evidenceActivity = LearningActivity(LearningActivityKind.detective);
final evidenceTime = DateTime.utc(2026, 1, 1, 12);

LearningSession evidenceSession({int planned = 1}) => LearningSession(
    id: 'session-1',
    learnerId: 'learnerA',
    activity: evidenceActivity,
    curriculumVersion: 'fidel-core-1',
    startedAt: evidenceTime,
    plannedItemCount: planned);

LearningAttempt evidenceAttempt(
        {String id = 'attempt-1',
        String prompt = 'prompt-1',
        int sequence = 1,
        int number = 1,
        bool correct = false,
        AssistanceState support = const AssistanceState(),
        CurriculumItemReference item = evidenceItem}) =>
    LearningAttempt(
        id: id,
        sessionId: 'session-1',
        learnerId: 'learnerA',
        activity: evidenceActivity,
        promptId: prompt,
        item: item,
        attemptNumber: number,
        sequence: sequence,
        occurredAt: evidenceTime,
        result: AssessmentResult.evaluate(correct: correct, support: support));
