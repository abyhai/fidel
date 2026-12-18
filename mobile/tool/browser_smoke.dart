// Test-only entry point. Build into build/web-smoke, never build/web.
// Its synthetic database and JS bridge are not part of the production main.
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/audio/audio_manifest.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/indexeddb_learning_repository.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/core/content/content_providers.dart';
import 'package:fidel_kids/core/content/content_storage_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'validate_audio_assets.dart';

SemanticsHandle? _semantics;

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final databaseName = Uri.base.queryParameters['smokeDatabase'] ?? '';
  if (!RegExp(r'^fidel_smoke_[a-z0-9_-]{1,80}$').hasMatch(databaseName)) {
    throw StateError(
        'This test entry requires an isolated synthetic database.');
  }
  // This is the real app asset host, unlike the pinned web-unit-test server.
  // Validate the same generated bundle/byte gate here in both real browsers.
  final generatedManifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final mascotPaths = generatedManifest
      .listAssets()
      .where((path) => path.startsWith('assets/mascots/'));
  if (mascotPaths.isEmpty ||
      (await rootBundle.load(mascotPaths.first)).lengthInBytes == 0) {
    throw StateError('The real generated mascot bundle was not loaded');
  }
  final audioInventory = await validateCurrentAudioBundle();
  if (AudioManifest.current.entries.isNotEmpty ||
      audioInventory.assets.isNotEmpty ||
      jsonEncode(audioInventory.toJson()) !=
          jsonEncode(AudioBundleInventory.current.toJson())) {
    throw StateError('The approved recording catalog must still be empty');
  }
  const audioBundleGate = {
    'realGeneratedBundle': true,
    'bundledMascotBytesRead': true,
    'approvedRecordings': 0,
    'validatedAudioAssets': 0,
  };
  final repository = await IndexedDbLearningRepository.open(
    databaseName: databaseName,
  );
  final container = ProviderContainer(overrides: [
    learningRepositoryOpenerProvider.overrideWithValue(() async => repository),
    contentStorageOpenerProvider.overrideWithValue(
        () => IndexedDbContentStorage.open(name: '${databaseName}_content')),
  ]);
  final controller = container.read(journeyProvider.notifier);
  await controller.ready;
  if (container.read(journeyProvider).snapshot == null) {
    container.dispose();
    throw StateError('The isolated smoke journey could not be hydrated.');
  }
  _semantics = SemanticsBinding.instance.ensureSemantics();
  final now = DateTime.utc(2026, 1, 1);

  Future<Map<String, Object?>> inspect() async {
    final journey = await repository.loadJourney();
    final profiles = journey.profiles;
    final result = <String, Object?>{
      'databaseName': databaseName,
      'audioBundleGate': audioBundleGate,
      'profiles': profiles.map((profile) => profile.toJson()).toList(),
      'preferences': journey.preferences.toJson(),
      'learnerPreferences': {
        for (final entry in journey.learnerPreferences.entries)
          entry.key: entry.value.toJson(),
      },
      'evidence': {
        for (final profile in profiles)
          profile.id: (await repository.evidenceSummary(profile.id)).toJson(),
      },
    };
    if (profiles.any((profile) => profile.id == 'smoke-a') &&
        profiles.any((profile) => profile.id == 'smoke-b')) {
      final a = await repository.loadMastery('smoke-a', 'ሀ');
      final b = await repository.loadMastery('smoke-b', 'ሀ');
      final report = await repository.learningReport('smoke-a', now);
      result.addAll({
        'attemptsA': a.attempts,
        'correctA': a.correct,
        'streakA': a.streak,
        'masteredA': a.mastered,
        'dueA': a.dueAt?.millisecondsSinceEpoch,
        'attemptsB': b.attempts,
        'streakB': b.streak,
        'reportAttemptsA': report.attempts,
        'reportPracticedA': report.practiced,
      });
    }
    return result;
  }

  Future<Map<String, Object?>> seed() async {
    if ((await repository.load()).isNotEmpty) {
      throw StateError('The synthetic smoke database must start empty.');
    }
    final a = ChildProfile(id: 'smoke-a', ageBand: AgeBand.preschool);
    final b = ChildProfile(id: 'smoke-b', ageBand: AgeBand.toddler);
    await repository.completeSetup(InitialJourneySetup(
      profile: a,
      language: AppLanguage.en,
      companion: JourneyCompanion.tera,
      soundEnabled: false,
      reduceMotion: true,
    ));
    await repository.replaceAll([a, b]);
    await repository.setCompanion(b.id, JourneyCompanion.anbessa);
    for (var index = 0; index < 3; index++) {
      await repository.recordAttempt('smoke-a', 'ሀ',
          correctAnswer: true, assisted: false, now: now);
    }
    await repository.recordAttempt('smoke-b', 'ሀ',
        correctAnswer: true, assisted: true, now: now);
    if (!await controller.retry()) {
      throw StateError('Synthetic setup could not be published to the app.');
    }
    await binding.endOfFrame;
    return inspect();
  }

  runApp(UncontrolledProviderScope(
    container: container,
    child: const FidelKidsApp(),
  ));
  await binding.endOfFrame;

  final api = JSObject();
  api.setProperty(
      'bootId'.toJS, DateTime.now().microsecondsSinceEpoch.toString().toJS);
  api.setProperty('databaseName'.toJS, databaseName.toJS);
  api.setProperty('inspect'.toJS,
      (() => inspect().then((value) => jsonEncode(value).toJS).toJS).toJS);
  api.setProperty('seed'.toJS,
      (() => seed().then((value) => jsonEncode(value).toJS).toJS).toJS);
  api.setProperty(
      'close'.toJS,
      (() {
        container.dispose();
        _semantics?.dispose();
        _semantics = null;
        return true.toJS;
      }).toJS);
  api.setProperty('ready'.toJS, true.toJS);
  globalContext.setProperty('fidelSmoke'.toJS, api);
}
