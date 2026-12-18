import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../profiles/child_profile.dart';
import '../profiles/learning_repository.dart';
import '../profiles/learning_archive.dart';
import '../progress/learning_report.dart';
import '../progress/adaptive_plan.dart';
import '../progress/matching_recommendations.dart';
import '../learning/learning_evidence_repository.dart';
import '../storage/profile_providers.dart';
import '../learning/evidence_write_lock.dart';
import 'journey_preferences.dart';

enum JourneyFailure { opening, saving }

/// Saves retain the last committed snapshot, keeping the shell and rounds alive.
class JourneyState {
  const JourneyState(
      {this.snapshot, this.busy = false, this.failure, this.cause});
  final JourneySnapshot? snapshot;
  final bool busy;
  final JourneyFailure? failure;
  final Object? cause;
}

final journeyProvider = StateNotifierProvider<JourneyController, JourneyState>(
    (ref) => JourneyController(ref));

final activeChildProvider = Provider<String?>((ref) => ref
    .watch(journeyProvider.select((state) => state.snapshot))
    ?.activeProfile
    ?.id);

final journeyClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// A display-cache revision only, never persisted as attempts or history.
final matchingSummaryRevisionProvider = StateProvider<int>((ref) => 0);
final restoredJourneyRevisionProvider = StateProvider<int>((ref) => 0);

class JourneyController extends StateNotifier<JourneyState> {
  JourneyController(this.ref) : super(const JourneyState(busy: true)) {
    ready = _hydrate();
  }
  final Ref ref;
  late final Future<void> ready;
  bool _reopen = false;

  Future<void> _hydrate() async {
    try {
      final repository = await ref.read(profileRepositoryProvider.future);
      final snapshot = await repository.loadJourney();
      if (mounted) state = JourneyState(snapshot: snapshot);
    } catch (error) {
      _reopen = true;
      if (mounted) {
        state = JourneyState(failure: JourneyFailure.opening, cause: error);
      }
    }
  }

  Future<bool> _save(
      Future<JourneySnapshot> Function(LearningRepository) operation) async {
    if (state.busy || ref.read(evidenceMutationCountProvider) != 0) {
      return false;
    }
    final previous = state.snapshot;
    state = JourneyState(snapshot: previous, busy: true);
    try {
      if (_reopen) {
        ref.invalidate(profileRepositoryProvider);
        _reopen = false;
      }
      final repository = await ref.read(profileRepositoryProvider.future);
      final saved = await operation(repository);
      if (!mounted) return false;
      state = JourneyState(snapshot: saved);
      ref.invalidate(childProfilesProvider);
      return true;
    } catch (error) {
      _reopen = true;
      if (mounted) {
        state = JourneyState(
            snapshot: previous,
            cause: error,
            failure: previous == null
                ? JourneyFailure.opening
                : JourneyFailure.saving);
      }
      return false;
    }
  }

  Future<bool> retry({bool reopen = false}) {
    if (state.busy) return Future.value(false);
    if (reopen) _reopen = true;
    return _save((repository) => repository.loadJourney());
  }

  Future<bool> setup(InitialJourneySetup setup) =>
      _save((repository) => repository.completeSetup(setup));

  Future<bool> restore(LearningArchive archive) async {
    final saved = await _save((repository) async {
      if (repository is! LearningArchiveRepository) {
        throw StateError('Backup unavailable');
      }
      await (repository as LearningArchiveRepository).restoreArchive(archive);
      return repository.loadJourney();
    });
    if (saved) {
      ref.read(matchingSummaryRevisionProvider.notifier).state++;
      ref.read(restoredJourneyRevisionProvider.notifier).state++;
    }
    return saved;
  }

  Future<bool> selectLearner(String? id) => _save((repository) async {
        await repository.selectActiveProfile(id);
        return repository.loadJourney();
      });

  Future<bool> preferences(AppPreferencesPatch patch) =>
      _save((repository) async {
        await repository.patchAppPreferences(patch);
        return repository.loadJourney();
      });

  Future<bool> companion(String id, JourneyCompanion companion) =>
      _save((repository) async {
        await repository.setCompanion(id, companion);
        return repository.loadJourney();
      });

  Future<bool> profiles(
          List<ChildProfile> Function(List<ChildProfile>) change) =>
      _save((repository) async {
        final current = await repository.load();
        await repository.replaceAll(change(current));
        return repository.loadJourney();
      });
}

class HomeRecommendation {
  const HomeRecommendation(this.report, this.dueCount, {this.plan});
  final LearningReport report;
  final int dueCount;
  final AdaptivePlan? plan;
}

/// Only the existing matching aggregates inform this card. Browsing, reading,
/// pronunciation and decorative stars are not interpreted as learning evidence.
final homeRecommendationProvider =
    FutureProvider<HomeRecommendation?>((ref) async {
  ref.watch(matchingSummaryRevisionProvider);
  final id = ref.watch(activeChildProvider);
  if (id == null) return null;
  final repository = await ref.watch(profileRepositoryProvider.future);
  final now = ref.read(journeyClockProvider)();
  final report = await repository.learningReport(id, now);
  if (repository is! LearningEvidenceRepository) {
    throw StateError('Adaptive progress is unavailable');
  }
  final summary =
      await (repository as LearningEvidenceRepository).evidenceSummary(id);
  final profiles = await repository.load();
  final child = profiles.where((p) => p.id == id).firstOrNull;
  if (child == null) return null;
  final plan = matchingRecommendations(summary, child.ageBand, now);
  final legacyDue = await repository.dueGlyphs(id, now);
  return HomeRecommendation(report, legacyDue.length, plan: plan);
});
