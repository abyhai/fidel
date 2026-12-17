import 'dart:async';

import 'package:fidel_kids/core/audio/audio_manifest.dart';
import 'package:fidel_kids/core/audio/offline_audio_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/audio_manifest_fixture.dart';

Future<void> settleAudio() async {
  for (var index = 0; index < 4; index++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class ControlledAudioTransport implements OfflineAudioTransport {
  final loads = <String>[];
  final plays = <String>[];
  final volumes = <double>[];
  final playbacks = <Completer<AudioTransportOutcome>>[];
  bool holdNextLoad = false;
  bool failLoad = false;
  bool failStop = false;
  bool failVolume = false;
  bool keepPlaybackFutureOnStop = false;
  Completer<void>? pendingLoad, stopBarrier, volumeBarrier;
  int stops = 0, disposals = 0, activeLoads = 0, maximumActiveLoads = 0;
  String? loaded;

  @override
  Future<void> load(PlayableAudio asset) async {
    loads.add(asset.assetId);
    activeLoads++;
    if (activeLoads > maximumActiveLoads) {
      maximumActiveLoads = activeLoads;
    }
    try {
      if (failLoad) {
        throw StateError('Synthetic missing bytes');
      }
      if (holdNextLoad) {
        holdNextLoad = false;
        final gate = Completer<void>();
        pendingLoad = gate;
        await gate.future;
      }
      loaded = asset.assetId;
    } finally {
      activeLoads--;
      pendingLoad = null;
    }
  }

  @override
  Future<AudioTransportOutcome> play() {
    plays.add(loaded!);
    final playback = Completer<AudioTransportOutcome>();
    playbacks.add(playback);
    return playback.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (stopBarrier != null) {
      await stopBarrier!.future;
    }
    if (failStop) {
      throw StateError('Synthetic stop failure');
    }
    if (pendingLoad?.isCompleted == false) {
      pendingLoad!.completeError(const AudioTransportCancelled());
    }
    if (!keepPlaybackFutureOnStop) {
      for (final playback in playbacks) {
        if (!playback.isCompleted) {
          playback.complete(AudioTransportOutcome.cancelled);
        }
      }
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
    if (failVolume) {
      throw StateError('Synthetic native volume failure');
    }
    if (volumeBarrier != null) {
      await volumeBarrier!.future;
    }
  }

  @override
  Future<void> dispose() async {
    disposals++;
    if (pendingLoad?.isCompleted == false) {
      pendingLoad!.completeError(const AudioTransportCancelled());
    }
    if (!keepPlaybackFutureOnStop) {
      for (final playback in playbacks) {
        if (!playback.isCompleted) {
          playback.complete(AudioTransportOutcome.cancelled);
        }
      }
    }
  }
}

void main() {
  late ControlledAudioTransport transport;
  late OfflineAudioService service;
  final first = fixturePlayableAudio();
  final second = fixturePlayableAudio(glyph: 'ሁ');
  final third = fixturePlayableAudio(glyph: 'ሂ');
  late Object owner;

  setUp(() {
    transport = ControlledAudioTransport();
    service = OfflineAudioService(transport: transport);
    owner = Object();
  });
  tearDown(() async => service.dispose());

  test(
      'request accepts without awaiting playback completion; stop remains available',
      () async {
    expect(await service.play(first, owner: owner), isTrue);
    expect(service.state.status, OfflineAudioStatus.playing);
    expect(service.state.assetId, first.assetId);
    expect(service.isCurrentOwner(owner), isTrue);
    expect(transport.playbacks.single.isCompleted, isFalse);
    expect(await service.stop(owner: owner), isTrue);
    expect(service.state.status, OfflineAudioStatus.idle);
    expect(service.state.owner, isNull);
    expect(transport.plays, [first.assetId]);
  });

  test(
      'latest rapid request waits pending-load cancellation and coalesces obsolete taps',
      () async {
    transport.holdNextLoad = true;
    final a = service.play(first, owner: owner);
    await settleAudio();
    expect(transport.loads, [first.assetId]);
    transport.stopBarrier = Completer<void>();
    final b = service.play(second, owner: owner);
    final c = service.play(third, owner: owner);
    await settleAudio();
    expect(await a, isFalse);
    expect(await b, isFalse);
    expect(transport.loads, [first.assetId]);
    expect(transport.plays, isEmpty);
    transport.stopBarrier!.complete();
    expect(await c, isTrue);
    expect(transport.loads, [first.assetId, third.assetId]);
    expect(transport.plays, [third.assetId]);
    expect(transport.maximumActiveLoads, 1);
    expect(service.state.assetId, third.assetId);
  });

  test('stale route disposal cannot stop a newer owner', () async {
    final oldOwner = owner;
    final newOwner = Object();
    await service.play(first, owner: oldOwner);
    await service.play(second, owner: newOwner);
    final stoppedBefore = transport.stops;
    expect(await service.stop(owner: oldOwner), isFalse);
    expect(transport.stops, stoppedBefore);
    expect(service.isCurrentOwner(newOwner), isTrue);
    expect(service.state.assetId, second.assetId);
    expect(await service.stop(owner: newOwner), isTrue);
  });

  test('mute cancels a pending load and unmute never replays old intent',
      () async {
    transport.holdNextLoad = true;
    final pending = service.play(first, owner: owner);
    await settleAudio();
    expect(await service.setMuted(true), isTrue);
    expect(await pending, isFalse);
    expect(service.state.status, OfflineAudioStatus.muted);
    expect(service.state.muted, isTrue);
    expect(service.state.owner, isNull);
    expect(await service.play(second, owner: owner), isFalse);
    await service.setMuted(false);
    await settleAudio();
    expect(transport.plays, isEmpty);
    expect(service.state.status, OfflineAudioStatus.idle);
    expect(await service.play(second, owner: owner), isTrue);
  });

  test(
      'inactive lifecycle stops playback and resume requires an explicit request',
      () async {
    await service.play(first, owner: owner);
    expect(await service.setActive(false), isTrue);
    expect(service.state.status, OfflineAudioStatus.inactive);
    expect(await service.play(second, owner: owner), isFalse);
    await service.setActive(true);
    await settleAudio();
    expect(transport.plays, [first.assetId]);
    expect(service.state.owner, isNull);
    expect(await service.play(second, owner: owner), isTrue);
  });

  test(
      'missing local audio reports a typed failure and later valid request can recover',
      () async {
    transport.failLoad = true;
    expect(await service.play(first, owner: owner), isFalse);
    expect(service.state.status, OfflineAudioStatus.failed);
    expect(service.state.failure, OfflineAudioFailure.loadFailed);
    expect(transport.plays, isEmpty);
    transport.failLoad = false;
    expect(await service.play(second, owner: owner), isTrue);
    expect(service.state.failure, isNull);
  });

  test(
      'late completion or error from an obsolete clip cannot replace the latest state',
      () async {
    transport.keepPlaybackFutureOnStop = true;
    await service.play(first, owner: owner);
    final old = transport.playbacks.last;
    await service.play(second, owner: owner);
    old.completeError(StateError('Late obsolete decode error'));
    await settleAudio();
    expect(service.state.status, OfflineAudioStatus.playing);
    expect(service.state.assetId, second.assetId);
    expect(service.state.failure, isNull);
    transport.playbacks.last.complete(AudioTransportOutcome.completed);
    await settleAudio();
    expect(service.state.status, OfflineAudioStatus.completed);
    expect(service.state.owner, isNull);
  });

  test('current playback failure stops safely and does not claim completion',
      () async {
    await service.play(first, owner: owner);
    transport.playbacks.single
        .completeError(StateError('Synthetic decoder error'));
    await settleAudio();
    expect(service.state.status, OfflineAudioStatus.failed);
    expect(service.state.failure, OfflineAudioFailure.playbackFailed);
    expect(await service.play(second, owner: owner), isTrue);
  });

  test('interruption stops without automatically replaying the clip', () async {
    await service.play(first, owner: owner);
    transport.playbacks.single.complete(AudioTransportOutcome.interrupted);
    await settleAudio();
    expect(service.state.status, OfflineAudioStatus.idle);
    expect(service.state.owner, isNull);
    expect(transport.plays, [first.assetId]);
    expect(transport.stops, greaterThan(1));
  });

  test(
      'volume rejects invalid values and serializes the latest requested setting',
      () async {
    for (final value in [-0.1, 1.1, double.nan, double.infinity]) {
      await expectLater(service.setVolume(value), throwsArgumentError);
    }
    expect(transport.volumes, isEmpty);
    transport.volumeBarrier = Completer<void>();
    final quiet = service.setVolume(0.2);
    await settleAudio();
    final louder = service.setVolume(0.8);
    transport.volumeBarrier!.complete();
    expect(await quiet, isTrue);
    expect(await louder, isTrue);
    expect(transport.volumes, [0.2, 0.8]);
    expect(service.state.volume, 0.8);
  });

  test('failed cancellation closes the transport and blocks another load',
      () async {
    await service.play(first, owner: owner);
    transport.failStop = true;
    expect(await service.play(second, owner: owner), isFalse);
    expect(service.state.status, OfflineAudioStatus.failed);
    expect(service.state.failure, OfflineAudioFailure.stopFailed);
    expect(transport.disposals, 1);
    expect(await service.play(third, owner: owner), isFalse);
    expect(transport.loads, [first.assetId]);
    expect(await service.setMuted(true), isFalse);
    expect(await service.setMuted(false), isFalse);
    expect(await service.setActive(false), isFalse);
    expect(await service.setActive(true), isFalse);
    expect(await service.stop(), isFalse);
    expect(service.state.status, OfflineAudioStatus.failed);
    expect(service.state.failure, OfflineAudioFailure.stopFailed);
    await service.dispose();
    expect(transport.disposals, 1);
  });

  test('volume failure stops playback and remains a recoverable typed failure',
      () async {
    await service.play(first, owner: owner);
    transport.failVolume = true;
    final previousStops = transport.stops;
    expect(await service.setVolume(0.2), isFalse);
    expect(service.state.status, OfflineAudioStatus.failed);
    expect(service.state.failure, OfflineAudioFailure.volumeFailed);
    expect(transport.stops, previousStops + 1);
    expect(transport.playbacks.single.isCompleted, isTrue);
    transport.failVolume = false;
    expect(await service.play(second, owner: owner), isTrue);
    expect(service.state.assetId, second.assetId);
    expect(service.state.volume, 0.2);
  });

  test(
      'disposal cancels held load, closes once and ignores later playback failures',
      () async {
    transport.holdNextLoad = true;
    final pending = service.play(first, owner: owner);
    await settleAudio();
    final firstDispose = service.dispose();
    expect(identical(firstDispose, service.dispose()), isTrue);
    await firstDispose;
    expect(await pending, isFalse);
    expect(service.state.status, OfflineAudioStatus.disposed);
    expect(service.state.owner, isNull);
    expect(transport.disposals, 1);
    expect(await service.play(second, owner: owner), isFalse);
    expect(transport.plays, isEmpty);
  });

  test('disposed service never emits a late error or restores playback',
      () async {
    transport.keepPlaybackFutureOnStop = true;
    final states = <OfflineAudioState>[];
    final subscription = service.states.listen(states.add);
    await service.play(first, owner: owner);
    await service.dispose();
    transport.playbacks.single.completeError(StateError('Late disposed error'));
    await settleAudio();
    expect(states.last.status, OfflineAudioStatus.disposed);
    expect(service.state.status, OfflineAudioStatus.disposed);
    expect(transport.plays, [first.assetId]);
    await subscription.cancel();
  });
}
