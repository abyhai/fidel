import '../profiles/child_profile.dart';

enum AppLanguage { en, am }

/// Stable preference identifiers, independent of the presentation widgets.
enum JourneyCompanion { buna, tera, anbessa }

final class AppPreferences {
  const AppPreferences({
    this.activeProfileId,
    this.language = AppLanguage.en,
    this.soundEnabled = true,
    this.reduceMotion = false,
    this.setupComplete = false,
  });

  final String? activeProfileId;
  final AppLanguage language;
  final bool soundEnabled;
  final bool reduceMotion;
  final bool setupComplete;

  /// A saved preference may reduce motion further, never override the OS.
  bool effectiveReduceMotion(bool systemReduceMotion) =>
      systemReduceMotion || reduceMotion;

  Map<String, Object?> toJson() => {
        'activeProfileId': activeProfileId,
        'language': language.name,
        'soundEnabled': soundEnabled,
        'reduceMotion': reduceMotion,
        'setupComplete': setupComplete,
      };

  factory AppPreferences.fromJson(Map<Object?, Object?> json) {
    _keys(json, {
      'activeProfileId',
      'language',
      'soundEnabled',
      'reduceMotion',
      'setupComplete',
    });
    final active = json['activeProfileId'];
    if (active != null &&
        (active is! String || !isValidJourneyProfileId(active))) {
      throw const FormatException('Invalid active profile identifier');
    }
    final language = AppLanguage.values
        .where((value) => value.name == json['language'])
        .firstOrNull;
    if (language == null ||
        json['soundEnabled'] is! bool ||
        json['reduceMotion'] is! bool ||
        json['setupComplete'] is! bool) {
      throw const FormatException('Invalid app preferences');
    }
    return AppPreferences(
      activeProfileId: active as String?,
      language: language,
      soundEnabled: json['soundEnabled'] as bool,
      reduceMotion: json['reduceMotion'] as bool,
      setupComplete: json['setupComplete'] as bool,
    );
  }

  AppPreferences withActiveProfile(String? profileId) {
    if (profileId != null && !isValidJourneyProfileId(profileId)) {
      throw const FormatException('Invalid active profile identifier');
    }
    return AppPreferences(
      activeProfileId: profileId,
      language: language,
      soundEnabled: soundEnabled,
      reduceMotion: reduceMotion,
      setupComplete: setupComplete,
    );
  }

  AppPreferences apply(AppPreferencesPatch patch) => AppPreferences(
        activeProfileId: activeProfileId,
        language: patch.language ?? language,
        soundEnabled: patch.soundEnabled ?? soundEnabled,
        reduceMotion: patch.reduceMotion ?? reduceMotion,
        setupComplete: setupComplete,
      );
}

/// Only supplied fields change. Active selection has its own nullable operation;
/// setup completion can only be established by a migration or atomic setup.
final class AppPreferencesPatch {
  const AppPreferencesPatch({
    this.language,
    this.soundEnabled,
    this.reduceMotion,
  });

  final AppLanguage? language;
  final bool? soundEnabled;
  final bool? reduceMotion;
}

final class LearnerPreferences {
  const LearnerPreferences({
    required this.profileId,
    this.companion = JourneyCompanion.buna,
  });

  final String profileId;
  final JourneyCompanion companion;

  Map<String, Object> toJson() => {
        'profileId': profileId,
        'companion': companion.name,
      };

  factory LearnerPreferences.fromJson(Map<Object?, Object?> json) {
    _keys(json, {'profileId', 'companion'});
    final id = json['profileId'];
    final companion = JourneyCompanion.values
        .where((value) => value.name == json['companion'])
        .firstOrNull;
    if (id is! String || !isValidJourneyProfileId(id) || companion == null) {
      throw const FormatException('Invalid learner preferences');
    }
    return LearnerPreferences(profileId: id, companion: companion);
  }
}

/// One consistent read of profiles, app settings and learner companions.
final class JourneySnapshot {
  JourneySnapshot({
    required List<ChildProfile> profiles,
    required this.preferences,
    required Map<String, LearnerPreferences> learnerPreferences,
  })  : profiles = List.unmodifiable(profiles),
        learnerPreferences = Map.unmodifiable(learnerPreferences) {
    final ids = this.profiles.map((profile) => profile.id).toSet();
    if (this.profiles.length > 8 ||
        ids.length != this.profiles.length ||
        this.learnerPreferences.length != ids.length ||
        this.learnerPreferences.entries.any((entry) =>
            entry.key != entry.value.profileId || !ids.contains(entry.key))) {
      throw const FormatException('Invalid journey profile collection');
    }
    AppPreferences.fromJson(preferences.toJson());
    if (!preferences.setupComplete &&
        (this.profiles.isNotEmpty || preferences.activeProfileId != null)) {
      throw const FormatException('Inconsistent initial setup state');
    }
    for (final learner in this.learnerPreferences.values) {
      LearnerPreferences.fromJson(learner.toJson());
    }
    if (preferences.activeProfileId != null &&
        !ids.contains(preferences.activeProfileId)) {
      throw const FormatException('Unresolved active profile');
    }
  }

  final List<ChildProfile> profiles;
  final AppPreferences preferences;
  final Map<String, LearnerPreferences> learnerPreferences;

  ChildProfile? get activeProfile => profiles
      .where((profile) => profile.id == preferences.activeProfileId)
      .firstOrNull;

  LearnerPreferences? get activeLearnerPreferences =>
      learnerPreferences[preferences.activeProfileId];
}

final class InitialJourneySetup {
  const InitialJourneySetup({
    required this.profile,
    this.language = AppLanguage.en,
    this.companion = JourneyCompanion.buna,
    this.soundEnabled = true,
    this.reduceMotion = false,
  });

  final ChildProfile profile;
  final AppLanguage language;
  final JourneyCompanion companion;
  final bool soundEnabled;
  final bool reduceMotion;
}

bool isValidJourneyProfileId(String value) =>
    RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(value);

void _keys(Map<Object?, Object?> json, Set<String> keys) {
  if (json.length != keys.length || !json.keys.every(keys.contains)) {
    throw const FormatException('Invalid or unsupported preference record');
  }
}
