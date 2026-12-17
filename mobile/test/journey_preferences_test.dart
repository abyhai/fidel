import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fresh defaults are explicit and motion always respects the OS', () {
    const preferences = AppPreferences();
    expect(preferences.toJson(), {
      'activeProfileId': null,
      'language': 'en',
      'soundEnabled': true,
      'reduceMotion': false,
      'setupComplete': false,
    });
    expect(preferences.effectiveReduceMotion(false), isFalse);
    expect(preferences.effectiveReduceMotion(true), isTrue);
    const reduced = AppPreferences(reduceMotion: true);
    expect(reduced.effectiveReduceMotion(false), isTrue);
    expect(reduced.effectiveReduceMotion(true), isTrue);
  });

  test('app patches preserve unrelated fields and explicit null clears active',
      () {
    const preferences = AppPreferences(
      activeProfileId: 'learner',
      language: AppLanguage.am,
      soundEnabled: false,
      setupComplete: true,
    );
    final patched = preferences.apply(
        const AppPreferencesPatch(reduceMotion: true, soundEnabled: true));
    expect(patched.language, AppLanguage.am);
    expect(patched.activeProfileId, 'learner');
    expect(patched.setupComplete, isTrue);
    expect(patched.soundEnabled, isTrue);
    expect(patched.reduceMotion, isTrue);
    expect(patched.withActiveProfile(null).activeProfileId, isNull);
    expect(patched.withActiveProfile(null).language, AppLanguage.am);
    expect(
        () => patched.withActiveProfile('../learner'), throwsFormatException);
  });

  test('typed app and companion preferences round trip', () {
    for (final language in AppLanguage.values) {
      final preferences = AppPreferences(
          language: language,
          activeProfileId: 'learner_1',
          soundEnabled: false,
          reduceMotion: true,
          setupComplete: true);
      expect(AppPreferences.fromJson(preferences.toJson()).toJson(),
          preferences.toJson());
    }
    for (final companion in JourneyCompanion.values) {
      final preferences =
          LearnerPreferences(profileId: 'learner', companion: companion);
      expect(LearnerPreferences.fromJson(preferences.toJson()).toJson(),
          preferences.toJson());
    }
  });

  test('unknown, missing and mistyped app preferences are rejected', () {
    final baseline = const AppPreferences().toJson();
    for (final invalid in [
      {...baseline, 'language': 'unknown'},
      {...baseline, 'soundEnabled': 1},
      {...baseline, 'reduceMotion': 'false'},
      {...baseline, 'setupComplete': null},
      {...baseline, 'activeProfileId': '../learner'},
      {...baseline, 'activeProfileId': 12},
      {...baseline, 'futureField': true},
      {...baseline}..remove('language'),
    ]) {
      expect(() => AppPreferences.fromJson(invalid), throwsFormatException);
    }
  });

  test('unknown or malformed learner preferences are rejected', () {
    for (final invalid in [
      {'profileId': 'learner', 'companion': 'unknown'},
      {'profileId': '../learner', 'companion': 'buna'},
      {'profileId': 'learner', 'companion': 1},
      {
        'profileId': 'learner',
        'companion': 'buna',
        'nickname': 'not collected'
      },
    ]) {
      expect(() => LearnerPreferences.fromJson(invalid), throwsFormatException);
    }
  });

  test('a journey snapshot owns immutable matching profile collections', () {
    final profile = ChildProfile(id: 'learner', ageBand: AgeBand.toddler);
    final profiles = [profile];
    final learners = {
      'learner': const LearnerPreferences(profileId: 'learner'),
    };
    final snapshot = JourneySnapshot(
      profiles: profiles,
      preferences:
          const AppPreferences(activeProfileId: 'learner', setupComplete: true),
      learnerPreferences: learners,
    );
    profiles.clear();
    learners.clear();
    expect(snapshot.activeProfile, same(profile));
    expect(snapshot.activeLearnerPreferences!.companion, JourneyCompanion.buna);
    expect(() => snapshot.profiles.clear(), throwsUnsupportedError);
    expect(() => snapshot.learnerPreferences.clear(), throwsUnsupportedError);
  });

  test(
      'snapshot rejects inconsistent setup, unresolved active and missing prefs',
      () {
    final profile = ChildProfile(id: 'learner', ageBand: AgeBand.preschool);
    const learner = LearnerPreferences(profileId: 'learner');
    expect(
        () => JourneySnapshot(
            profiles: [profile],
            preferences: const AppPreferences(),
            learnerPreferences: {'learner': learner}),
        throwsFormatException);
    expect(
        () => JourneySnapshot(
            profiles: [profile],
            preferences: const AppPreferences(
                activeProfileId: 'missing', setupComplete: true),
            learnerPreferences: {'learner': learner}),
        throwsFormatException);
    expect(
        () => JourneySnapshot(
            profiles: [profile],
            preferences: const AppPreferences(setupComplete: true),
            learnerPreferences: {}),
        throwsFormatException);
    expect(
        () => JourneySnapshot(
            profiles: [],
            preferences: const AppPreferences(setupComplete: true),
            learnerPreferences: {'learner': learner}),
        throwsFormatException);
  });
}
