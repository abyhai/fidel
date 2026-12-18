import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/durable_evidence.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/profiles/child_profile.dart';
import '../../core/progress/adventure_progress.dart';

final class AdventureViewData {
  AdventureViewData(this.profile, this.summary, this.now)
      : rewards = AdventureRewards({
          for (final row in summary.activities.values)
            row.activity.kind: row.completedSessions
        }) {
    if (profile.id != summary.learnerId) {
      throw StateError('Adventure learner differs');
    }
  }
  final ChildProfile profile;
  final LearnerEvidenceSummary summary;
  final DateTime now;
  final AdventureRewards rewards;
  List<AdventureQuest> get quests =>
      AdventureRewards.quests(profile.ageBand, summary.adventure, now);
}

final adventureViewProvider = FutureProvider<AdventureViewData?>((ref) async {
  ref.watch(matchingSummaryRevisionProvider);
  final snapshot = ref.watch(journeyProvider.select((state) => state.snapshot));
  final profile = snapshot?.activeProfile;
  if (profile == null) return null;
  final repository = await ref.watch(learningEvidenceRepositoryProvider.future);
  final summary = await repository.evidenceSummary(profile.id);
  return AdventureViewData(
      profile, summary, ref.read(journeyClockProvider)().toUtc());
});
