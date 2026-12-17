import 'dart:async';

import 'package:fidel_kids/core/audio/just_audio_transport.dart';
import 'package:fidel_kids/core/audio/offline_audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

import 'support/audio_manifest_fixture.dart';

/// Models only the pinned public AudioPlayer methods used by the adapter.
/// No plugin, speaker, media or educational approval is created by this fake.
class ControlledAudioPlayer implements AudioPlayer {
  final assets = <String>[];
  final volumes = <double>[];
  final playbacks = <Completer<void>>[];
  Completer<Duration?>? loadGate;
  Completer<void>? stopGate, volumeGate;
  int stops = 0, disposals = 0, activeVolumes = 0, maximumActiveVolumes = 0;
  @override
  ProcessingState processingState = ProcessingState.idle;

  @override
  Future<Duration?> setAsset(String assetPath,
      {String? package,
      bool preload = true,
      Duration? initialPosition,
      dynamic tag}) async {
    assets.add(assetPath);
    processingState = ProcessingState.loading;
    final gate = loadGate;
    if (gate != null) {
      return gate.future;
    }
    processingState = ProcessingState.ready;
    return const Duration(seconds: 1);
  }

  @override
  Future<void> play() {
    final playback = Completer<void>();
    playbacks.add(playback);
    return playback.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (stopGate != null) {
      await stopGate!.future;
    }
    processingState = ProcessingState.idle;
    // Native work is cancelled at acknowledgement; its Dart result may still
    // arrive later. The transport must fence that late result independently.
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
    activeVolumes++;
    if (activeVolumes > maximumActiveVolumes) {
      maximumActiveVolumes = activeVolumes;
    }
    try {
      if (volumeGate != null) {
        await volumeGate!.future;
      }
    } finally {
      activeVolumes--;
    }
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
      'Unexpected AudioPlayer call ${invocation.memberName}');
}

Future<void> settleTransport() async {
  for (var index = 0; index < 4; index++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late ControlledAudioPlayer player;
  late JustAudioTransport transport;
  late int allocations;
  final first = fixturePlayableAudio();
  final second = fixturePlayableAudio(glyph: 'ሁ');

  setUp(() {
    allocations = 0;
    player = ControlledAudioPlayer();
    transport = JustAudioTransport(playerFactory: () {
      allocations++;
      return player;
    });
  });
  tearDown(() => transport.dispose());

  test('empty/disabled use allocates no player for volume, stop or disposal',
      () async {
    await transport.setVolume(0.4);
    await transport.stop();
    await transport.dispose();
    await transport.dispose();
    expect(allocations, 0);
    expect(player.assets, isEmpty);
    expect(player.disposals, 0);
  });

  test('one lazy player uses reviewed bundled setAsset and retained volume',
      () async {
    await transport.setVolume(0.3);
    await transport.load(first);
    expect(allocations, 1);
    expect(player.assets, [first.bundledAssetPath]);
    expect(player.volumes, [0.3]);
    final playback = transport.play();
    await settleTransport();
    player.processingState = ProcessingState.completed;
    player.playbacks.single.complete();
    expect(await playback, AudioTransportOutcome.completed);
    await transport.stop();
    await transport.load(second);
    expect(allocations, 1);
    expect(player.assets, [first.bundledAssetPath, second.bundledAssetPath]);
  });

  test(
      'load cancellation settles only after stop ack and ignores old native failure',
      () async {
    final oldLoad = Completer<Duration?>();
    player.loadGate = oldLoad;
    var settled = false;
    final loading = transport.load(first).then<Object?>((_) {
      settled = true;
      return null;
    }, onError: (Object error) {
      settled = true;
      return error;
    });
    await settleTransport();
    expect(player.assets, [first.bundledAssetPath]);
    player.stopGate = Completer<void>();
    final stopping = transport.stop();
    await settleTransport();
    expect(settled, isFalse);
    player.stopGate!.complete();
    await stopping;
    expect(await loading, isA<AudioTransportCancelled>());
    player.loadGate = null;
    await transport.load(second);
    final playing = transport.play();
    await settleTransport();
    oldLoad.completeError(StateError('Late cancelled native load error'));
    await settleTransport();
    expect(player.playbacks, hasLength(1));
    expect(player.assets.last, second.bundledAssetPath);
    player.processingState = ProcessingState.completed;
    player.playbacks.single.complete();
    expect(await playing, AudioTransportOutcome.completed);
  });

  test('a cancelled load that later succeeds cannot cause old playback',
      () async {
    final oldLoad = Completer<Duration?>();
    player.loadGate = oldLoad;
    final loading = transport
        .load(first)
        .then<Object?>((_) => null, onError: (Object error) => error);
    await settleTransport();
    await transport.stop();
    expect(await loading, isA<AudioTransportCancelled>());
    oldLoad.complete(const Duration(seconds: 1));
    await settleTransport();
    expect(player.playbacks, isEmpty);
  });

  test(
      'stop resolves a playback wrapper even if native play future replies late',
      () async {
    await transport.load(first);
    final playing = transport.play();
    await settleTransport();
    await transport.stop();
    expect(await playing, AudioTransportOutcome.cancelled);
    player.playbacks.single
        .completeError(StateError('Late stopped playback error'));
    await settleTransport();
    expect(player.playbacks, hasLength(1));
  });

  test('an interrupted native play is distinguished from natural completion',
      () async {
    await transport.load(first);
    final playing = transport.play();
    await settleTransport();
    player.processingState = ProcessingState.ready;
    player.playbacks.single.complete();
    expect(await playing, AudioTransportOutcome.interrupted);
  });

  test(
      'dispose fences pending loads/playbacks and never allocates a replacement',
      () async {
    await transport.load(first);
    final playing = transport.play();
    await settleTransport();
    await transport.dispose();
    expect(await playing, AudioTransportOutcome.cancelled);
    player.playbacks.single
        .completeError(StateError('Late disposed playback error'));
    await settleTransport();
    await expectLater(transport.load(second), throwsStateError);
    await expectLater(transport.play(), throwsStateError);
    await transport.stop();
    expect(allocations, 1);
    expect(player.disposals, 1);
  });

  test('invalid volume never reaches or allocates a player', () async {
    for (final value in [-1.0, 2.0, double.nan, double.infinity]) {
      await expectLater(transport.setVolume(value), throwsArgumentError);
    }
    expect(allocations, 0);
    await transport.load(first);
    expect(player.volumes, [1.0]);
  });

  test('dispose cancels a held load and observes its later native error',
      () async {
    final oldLoad = Completer<Duration?>();
    player.loadGate = oldLoad;
    final loading = transport
        .load(first)
        .then<Object?>((_) => null, onError: (Object error) => error);
    await settleTransport();
    await transport.dispose();
    expect(await loading, isA<AudioTransportCancelled>());
    oldLoad.completeError(StateError('Late load error after disposal'));
    await settleTransport();
    expect(player.assets, [first.bundledAssetPath]);
    expect(player.playbacks, isEmpty);
    expect(player.disposals, 1);
    expect(allocations, 1);
  });

  test('load-time volume and later changes share one native update queue',
      () async {
    player.volumeGate = Completer<void>();
    final loading = transport.load(first);
    await settleTransport();
    final quieter = transport.setVolume(0.2);
    await settleTransport();
    expect(player.volumes, [1.0]);
    expect(player.assets, isEmpty);
    player.volumeGate!.complete();
    await loading;
    await quieter;
    expect(player.volumes, [1.0, 0.2]);
    expect(player.maximumActiveVolumes, 1);
    expect(player.assets, [first.bundledAssetPath]);
  });
}
