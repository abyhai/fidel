import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'audio_manifest.dart';
import 'offline_audio_service.dart';

/// Allocates no plugin/player until a reviewed bundled descriptor is loaded.
final class JustAudioTransport implements OfflineAudioTransport {
  JustAudioTransport({AudioPlayer Function()? playerFactory})
      : _playerFactory = playerFactory ?? (() => AudioPlayer());
  final AudioPlayer Function() _playerFactory;
  AudioPlayer? _player;
  bool _disposed = false;
  double _volume = 1;
  int _generation = 0;
  Completer<void>? _loadCancellation, _playCancellation;
  Future<void>? _disposal;
  Future<void> _volumeTail = Future.value();

  void _requireOpen() {
    if (_disposed) {
      throw StateError('Offline audio transport was disposed');
    }
  }

  @override
  Future<void> load(PlayableAudio asset) async {
    _requireOpen();
    validateLocalAudioPath(asset.bundledAssetPath);
    if (asset.purpose != AudioPurpose.narration) {
      throw ArgumentError('Only reviewed narration is enabled');
    }
    final generation = ++_generation;
    final cancellation = Completer<void>();
    _loadCancellation = cancellation;
    final player = _player ??= _playerFactory();
    try {
      final loading = () async {
        await setVolume(_volume);
        if (_disposed || generation != _generation) {
          throw const AudioTransportCancelled();
        }
        await player.setAsset(asset.bundledAssetPath);
      }();
      await Future.any<void>([
        loading,
        cancellation.future.then((_) => throw const AudioTransportCancelled()),
      ]);
      if (_disposed || generation != _generation) {
        throw const AudioTransportCancelled();
      }
    } finally {
      if (identical(_loadCancellation, cancellation)) {
        _loadCancellation = null;
      }
    }
  }

  @override
  Future<AudioTransportOutcome> play() async {
    _requireOpen();
    final player = _player ?? (throw StateError('Load reviewed audio first'));
    final generation = _generation;
    final cancellation = Completer<void>();
    _playCancellation = cancellation;
    try {
      return await Future.any<AudioTransportOutcome>([
        player.play().then((_) {
          if (_disposed || generation != _generation) {
            return AudioTransportOutcome.cancelled;
          }
          return player.processingState == ProcessingState.completed
              ? AudioTransportOutcome.completed
              : AudioTransportOutcome.interrupted;
        }),
        cancellation.future.then((_) => AudioTransportOutcome.cancelled),
      ]);
    } finally {
      if (identical(_playCancellation, cancellation)) {
        _playCancellation = null;
      }
    }
  }

  @override
  Future<void> stop() async {
    if (_disposed) {
      return;
    }
    ++_generation;
    final load = _loadCancellation, play = _playCancellation;
    try {
      await _player?.stop();
    } finally {
      // Complete only after the native stop acknowledgement. A late setAsset
      // result is observed by Future.any but cannot make its old request play.
      if (load?.isCompleted == false) {
        load!.complete();
      }
      if (play?.isCompleted == false) {
        play!.complete();
      }
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    _requireOpen();
    if (!volume.isFinite || volume < 0 || volume > 1) {
      throw ArgumentError.value(
          volume, 'volume', 'Must be finite and within 0..1');
    }
    _volume = volume;
    final operation = _volumeTail.then((_) async {
      _requireOpen();
      // Loading also uses this queue. A pending load's older volume cannot
      // finish after a newer mute/volume request and restore that older value.
      await _player?.setVolume(_volume);
    });
    _volumeTail =
        operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    await operation;
  }

  @override
  Future<void> dispose() => _disposal ??= () async {
        _disposed = true;
        ++_generation;
        try {
          await _player?.dispose();
        } finally {
          if (_loadCancellation?.isCompleted == false) {
            _loadCancellation!.complete();
          }
          if (_playCancellation?.isCompleted == false) {
            _playCancellation!.complete();
          }
          _player = null;
        }
      }();
}
