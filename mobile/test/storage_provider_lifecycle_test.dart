import 'dart:async';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TrackedRepository implements LearningRepository {
  int closeCount = 0;
  final closed = Completer<void>();
  List<ChildProfile> profiles = [];
  AppPreferences preferences = const AppPreferences();
  final companions = <String, LearnerPreferences>{};

  @override
  Future<List<ChildProfile>> load() async => List.unmodifiable(profiles);

  @override
  Future<JourneySnapshot> loadJourney() async => JourneySnapshot(
      profiles: profiles,
      preferences: preferences,
      learnerPreferences: companions);

  @override
  Future<void> replaceAll(List<ChildProfile> replacement) async {
    final retained = replacement.map((profile) => profile.id).toSet();
    if (replacement.length > 8 || retained.length != replacement.length) {
      throw const FormatException('Invalid profiles');
    }
    profiles = List.of(replacement);
    companions.removeWhere((id, _) => !retained.contains(id));
    for (final profile in profiles) {
      companions.putIfAbsent(
          profile.id, () => LearnerPreferences(profileId: profile.id));
    }
    preferences = AppPreferences.fromJson({
      ...preferences.toJson(),
      'activeProfileId': retained.contains(preferences.activeProfileId)
          ? preferences.activeProfileId
          : null,
      'setupComplete': profiles.isNotEmpty || preferences.setupComplete,
    });
  }

  @override
  Future<JourneySnapshot> completeSetup(InitialJourneySetup setup) async {
    if (profiles.isNotEmpty || preferences.setupComplete) {
      throw StateError('Already configured');
    }
    profiles = [setup.profile];
    preferences = AppPreferences(
      activeProfileId: setup.profile.id,
      language: setup.language,
      soundEnabled: setup.soundEnabled,
      reduceMotion: setup.reduceMotion,
      setupComplete: true,
    );
    companions[setup.profile.id] = LearnerPreferences(
        profileId: setup.profile.id, companion: setup.companion);
    return loadJourney();
  }

  @override
  Future<AppPreferences> patchAppPreferences(AppPreferencesPatch patch) async =>
      preferences = preferences.apply(patch);

  @override
  Future<AppPreferences> selectActiveProfile(String? profileId) async {
    if (profileId != null &&
        !profiles.any((profile) => profile.id == profileId)) {
      throw const FormatException('Unknown learner');
    }
    return preferences = preferences.withActiveProfile(profileId);
  }

  @override
  Future<LearnerPreferences> setCompanion(
      String profileId, JourneyCompanion companion) async {
    if (!profiles.any((profile) => profile.id == profileId)) {
      throw const FormatException('Unknown learner');
    }
    return companions[profileId] =
        LearnerPreferences(profileId: profileId, companion: companion);
  }

  @override
  void close() {
    closeCount++;
    if (!closed.isCompleted) closed.complete();
  }

  // Unused operations deliberately fail if these lifecycle tests call them.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a repository that opens after disposal is closed, not leaked',
      () async {
    final opening = Completer<LearningRepository>();
    final repository = _TrackedRepository();
    final container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() => opening.future),
    ]);
    container.read(profileRepositoryProvider.future).ignore();
    container.dispose();
    opening.complete(repository);
    await repository.closed.future.timeout(const Duration(seconds: 2));
    expect(repository.closeCount, 1);
  });

  test('open failure is retryable and a successful connection closes once',
      () async {
    final repository = _TrackedRepository();
    var opens = 0;
    final container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        if (opens++ == 0) throw StateError('Storage unavailable');
        return repository;
      }),
    ]);
    await expectLater(
        container.read(profileRepositoryProvider.future), throwsStateError);
    container.invalidate(profileRepositoryProvider);
    expect(await container.read(profileRepositoryProvider.future),
        same(repository));
    expect(opens, 2);
    expect(repository.closeCount, 0);
    container.dispose();
    expect(repository.closeCount, 1);
  });

  testWidgets(
      'family storage error explains preservation and retries the opener',
      (tester) async {
    final repository = _TrackedRepository();
    var opens = 0;
    await tester.pumpWidget(ProviderScope(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        if (opens++ == 0) throw StateError('IndexedDB unavailable');
        return repository;
      }),
    ], child: const MaterialApp(home: ProfileScreen())));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Learning data could not be opened. Your saved data has not been reset.'),
        findsOneWidget);
    await tester.tap(find.text('Retry loading profiles'));
    await tester.pumpAndSettle();
    expect(opens, 2);
    expect(find.text('Retry loading profiles'), findsNothing);
    expect(find.textContaining('Grown-ups: what is '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
