import '../progress/learning_report.dart';
import '../progress/mastery.dart';
import '../journey/journey_preferences_repository.dart';
import 'profile_repository.dart';

/// Durable learner profiles and the existing provisional matching aggregates.
///
/// Implementations preserve ordering, isolate learners, atomically update an
/// attempt, and remove a deleted learner's progress. Session/event history is
/// a separate Phase 04 migration; these counters must not fabricate that history.
abstract interface class LearningRepository
    implements ProfileRepository, JourneyPreferencesRepository {
  Future<Mastery> loadMastery(String profileId, String glyph);

  Future<Mastery> recordAttempt(
    String profileId,
    String glyph, {
    required bool correctAnswer,
    required bool assisted,
    required DateTime now,
  });

  Future<List<String>> dueGlyphs(String profileId, DateTime now);
  Future<LearningReport> learningReport(String profileId, DateTime now);

  /// Releases the connection without deleting any stored learner data.
  void close();
}
