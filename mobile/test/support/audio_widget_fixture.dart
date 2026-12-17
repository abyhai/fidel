import 'dart:async';

import 'package:fidel_kids/core/audio/audio_manifest.dart';
import 'package:fidel_kids/core/audio/audio_providers.dart';
import 'package:fidel_kids/core/audio/offline_audio_service.dart';
import 'package:fidel_kids/core/audio/pronunciation_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'audio_manifest_fixture.dart';

/// Synthetic approved descriptors go through the real resolver. The fake port
/// supplies no recording, speaker approval, native plugin or playable media.
class WidgetPronunciationCatalog extends PronunciationCatalog {
  const WidgetPronunciationCatalog();
  @override
  PlayableAudio? playableFor(String glyph) =>
      ['ሀ', 'ሁ'].contains(glyph) ? fixturePlayableAudio(glyph: glyph) : null;
}

class WidgetAudioTransport implements OfflineAudioTransport {
  final loaded = <PlayableAudio>[];
  final playback = <Completer<AudioTransportOutcome>>[];
  Completer<void>? loadBarrier;
  bool failLoad = false;
  bool failStop = false;
  int plays = 0, stops = 0, disposals = 0;

  @override
  Future<void> load(PlayableAudio asset) async {
    loaded.add(asset);
    await loadBarrier?.future;
    if (failLoad) throw StateError('Synthetic load failure');
  }

  @override
  Future<AudioTransportOutcome> play() {
    plays++;
    final completion = Completer<AudioTransportOutcome>();
    playback.add(completion);
    return completion.future;
  }

  void complete() {
    for (final completion in playback) {
      if (!completion.isCompleted) {
        completion.complete(AudioTransportOutcome.completed);
      }
    }
  }

  @override
  Future<void> stop() async {
    stops++;
    if (failStop) throw StateError('Synthetic stop failure');
    for (final completion in playback) {
      if (!completion.isCompleted) {
        completion.complete(AudioTransportOutcome.cancelled);
      }
    }
  }

  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> dispose() async {
    disposals++;
    for (final completion in playback) {
      if (!completion.isCompleted) {
        completion.complete(AudioTransportOutcome.cancelled);
      }
    }
  }
}

class AudioWidgetFixture {
  AudioWidgetFixture({bool approved = true}) {
    service = OfflineAudioService(transport: transport);
    container = ProviderContainer(overrides: [
      offlineAudioServiceProvider.overrideWithValue(service),
      if (approved)
        pronunciationCatalogProvider
            .overrideWithValue(const WidgetPronunciationCatalog()),
    ]);
    context = container.read(audioContextControllerProvider);
  }
  final transport = WidgetAudioTransport();
  late final OfflineAudioService service;
  late final ProviderContainer container;
  late final AudioContextController context;
  final navigator = GlobalKey<NavigatorState>();

  Widget app(Widget child) => UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
          navigatorKey: navigator,
          navigatorObservers: [context.navigatorObserver],
          home: Scaffold(body: child)));

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    await service.dispose();
  }
}

Finder audioButton(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((widget) => widget is OutlinedButton));
