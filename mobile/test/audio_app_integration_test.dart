@TestOn('vm')
library;

import 'dart:async';

import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/audio/audio_providers.dart';
import 'package:fidel_kids/core/audio/offline_audio_service.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/audio_manifest_fixture.dart';
import 'support/audio_widget_fixture.dart';

class _AppAudioFixture {
  _AppAudioFixture(this.repository) {
    service = OfflineAudioService(transport: transport);
    container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider
          .overrideWithValue(() async => repository),
      offlineAudioServiceProvider.overrideWithValue(service),
    ]);
  }
  final SqliteProfileRepository repository;
  final transport = WidgetAudioTransport();
  late final OfflineAudioService service;
  late final ProviderContainer container;
  JourneyController get journey => container.read(journeyProvider.notifier);

  static Future<_AppAudioFixture> create({bool sound = true}) async {
    final repository = SqliteProfileRepository(sqlite3.openInMemory());
    final a = ChildProfile(id: 'audioA', ageBand: AgeBand.preschool);
    await repository
        .completeSetup(InitialJourneySetup(profile: a, soundEnabled: sound));
    await repository
        .replaceAll([a, ChildProfile(id: 'audioB', ageBand: AgeBand.toddler)]);
    final fixture = _AppAudioFixture(repository);
    await fixture.journey.ready;
    return fixture;
  }

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const FidelKidsApp()));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    await service.dispose();
  }
}

void main() {
  testWidgets(
      'actual app tab and committed learner changes stop the shared narration',
      (tester) async {
    final fixture = await _AppAudioFixture.create();
    try {
      await fixture.pump(tester);
      final context = fixture.container.read(audioContextControllerProvider);
      final beforeTab = context.generation;
      expect(
          await fixture.service.play(fixturePlayableAudio(), owner: Object()),
          isTrue);
      await tester.tap(find.text('Learn'));
      await tester.pumpAndSettle();
      expect(context.accepts(beforeTab), isFalse);
      expect(fixture.service.state.status, OfflineAudioStatus.idle);
      expect(fixture.transport.plays, 1);
      final beforeLearner = context.generation;
      expect(
          await fixture.service.play(fixturePlayableAudio(), owner: Object()),
          isTrue);
      expect(await fixture.journey.selectLearner('audioB'), isTrue);
      await tester.pumpAndSettle();
      expect(context.accepts(beforeLearner), isFalse);
      expect(fixture.service.state.status, OfflineAudioStatus.idle);
      expect(fixture.transport.plays, 2);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'actual saved sound preference blocks playback and enabling never replays',
      (tester) async {
    final fixture = await _AppAudioFixture.create(sound: false);
    try {
      await fixture.pump(tester);
      expect(fixture.service.state.muted, isTrue);
      expect(
          await fixture.service.play(fixturePlayableAudio(), owner: Object()),
          isFalse);
      expect(fixture.transport.loaded, isEmpty);
      expect(
          await fixture.journey
              .preferences(const AppPreferencesPatch(soundEnabled: true)),
          isTrue);
      await tester.pumpAndSettle();
      expect(fixture.service.state.muted, isFalse);
      expect(fixture.transport.plays, 0);
      expect(
          await fixture.service.play(fixturePlayableAudio(), owner: Object()),
          isTrue);
      expect(
          await fixture.journey
              .preferences(const AppPreferencesPatch(soundEnabled: false)),
          isTrue);
      await tester.pumpAndSettle();
      expect(fixture.service.state.status, OfflineAudioStatus.muted);
      expect(fixture.transport.plays, 1);
      expect((await fixture.repository.loadJourney()).preferences.soundEnabled,
          isFalse);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'actual app route push/pop and app disposal cancel the shared owner',
      (tester) async {
    final fixture = await _AppAudioFixture.create();
    try {
      await fixture.pump(tester);
      final navigator =
          tester.state<NavigatorState>(find.byType(Navigator).first);
      expect(
          await fixture.service.play(fixturePlayableAudio(), owner: Object()),
          isTrue);
      unawaited(navigator.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Grown-up route')))));
      await tester.pumpAndSettle();
      expect(fixture.service.state.status, OfflineAudioStatus.idle);
      expect(
          await fixture.service.play(fixturePlayableAudio(), owner: Object()),
          isTrue);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(fixture.service.state.status, OfflineAudioStatus.idle);
      expect(fixture.transport.plays, 2);
      expect(
          await fixture.service.play(fixturePlayableAudio(), owner: Object()),
          isTrue);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: fixture.container, child: const SizedBox.shrink()));
      await tester.pumpAndSettle();
      expect(fixture.service.state.status, OfflineAudioStatus.idle);
      expect(fixture.transport.plays, 3);
    } finally {
      await fixture.close(tester);
    }
  });
}
