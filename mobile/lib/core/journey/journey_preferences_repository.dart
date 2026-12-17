import 'journey_preferences.dart';

/// Implemented by the same durable connection as profiles and matching data.
abstract interface class JourneyPreferencesRepository {
  /// Atomically loads the full journey. A syntactically valid active ID whose
  /// learner no longer exists is cleared durably to null, never reassigned.
  /// Unknown schemas, malformed records and missing learner preferences fail.
  Future<JourneySnapshot> loadJourney();

  /// Creates the first learner, companion and app preferences in one transaction.
  /// Rejects an already completed setup or any existing learners without writes.
  Future<JourneySnapshot> completeSetup(InitialJourneySetup setup);

  /// Patches only supplied fields against the latest committed app preferences.
  Future<AppPreferences> patchAppPreferences(AppPreferencesPatch patch);

  /// A non-null ID must belong to a current learner. Null explicitly clears it.
  Future<AppPreferences> selectActiveProfile(String? profileId);

  Future<LearnerPreferences> setCompanion(
      String profileId, JourneyCompanion companion);
}
