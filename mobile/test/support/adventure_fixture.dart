import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';

/// Synthetic committed activity evidence for model/UI fixtures only.
Future<void> completeAdventure(
    SqliteProfileRepository repository, String learner,
    {LearningActivityKind kind =
        LearningActivityKind.personalizedPractice}) async {
  final ticket = await repository.prepareEvidenceSession(learner);
  var session = await repository.issueEvidenceSession(SessionIssueCommand(
      ticket: ticket,
      activity: LearningActivity(kind),
      curriculumVersion: 'fidel-core-1',
      plannedItemCount: 1));
  session = (await repository.applyEvidenceCommand(
          DurableEvidenceCommand.beginPrompt(
              sessionId: session.session.id,
              expectedRevision: 0,
              promptId: 'synthetic',
              item: gameGlyphReference('ሀ'))))
      .next;
  session = (await repository.applyEvidenceCommand(
          DurableEvidenceCommand.attempt(
              sessionId: session.session.id,
              expectedRevision: session.session.revision,
              correct: true,
              occurredAt: DateTime.now().toUtc())))
      .next;
  await repository.applyEvidenceCommand(DurableEvidenceCommand.finish(
      sessionId: session.session.id,
      expectedRevision: session.session.revision,
      completedAt: DateTime.now().toUtc()));
}
