import 'dart:async';

import 'audio_manifest.dart';

enum AudioTransportOutcome { completed, interrupted, cancelled }

final class AudioTransportCancelled implements Exception {
  const AudioTransportCancelled();
}

/// stop must acknowledge native cancellation before a subsequent load begins.
/// play is a playback-lifetime future; it is never awaited in the load worker.
abstract interface class OfflineAudioTransport {
  Future<void> load(PlayableAudio asset);
  Future<AudioTransportOutcome> play();
  Future<void> stop();
  Future<void> setVolume(double volume);
  Future<void> dispose();
}

enum OfflineAudioStatus {
  idle,
  loading,
  playing,
  completed,
  muted,
  inactive,
  failed,
  disposed,
}

enum OfflineAudioFailure {
  loadFailed,
  playbackFailed,
  stopFailed,
  volumeFailed,
  unsupportedPurpose,
}

final class OfflineAudioState {
  const OfflineAudioState(
      {required this.status,
      this.owner,
      this.asset,
      this.muted = false,
      this.active = true,
      this.volume = 1,
      this.failure,
      this.requestId = 0});
  final OfflineAudioStatus status;
  final Object? owner;
  final PlayableAudio? asset;
  final bool muted, active;
  final double volume;
  final OfflineAudioFailure? failure;
  final int requestId;
  String? get assetId => asset?.assetId;
  bool get isPlaying => status == OfflineAudioStatus.playing;
}

/// One local playback owner, no remote source, no history or learner identity.
/// A new request cancels old intent synchronously, then waits for the single
/// stop/cancellation barrier before the latest asset can load.
final class OfflineAudioService {
  OfflineAudioService({required OfflineAudioTransport transport})
      : _transport = transport;

  final OfflineAudioTransport _transport;
  final _states = StreamController<OfflineAudioState>.broadcast();
  OfflineAudioState _state =
      const OfflineAudioState(status: OfflineAudioStatus.idle);
  OfflineAudioState get state => _state;
  Stream<OfflineAudioState> get states => _states.stream;
  bool _muted = false, _active = true, _disposed = false, _unavailable = false;
  bool _transportDisposed = false;
  double _volume = 1;
  int _generation = 0;
  _AudioRequest? _current, _desired;
  Future<void>? _worker, _disposal, _transportDisposal;
  Future<bool>? _stopping;
  Future<void> _volumeTail = Future.value();

  bool isCurrentOwner(Object owner) => identical(_state.owner, owner);

  Future<bool> play(PlayableAudio asset, {required Object owner}) {
    if (_disposed ||
        _unavailable ||
        _muted ||
        !_active ||
        asset.purpose != AudioPurpose.narration) {
      return Future.value(false);
    }
    _cancelIntent();
    final request = _AudioRequest(++_generation, asset, owner);
    _current = _desired = request;
    _emit(OfflineAudioStatus.loading, request: request);
    request.stopped = _requestStop();
    _startWorker();
    return request.accepted.future;
  }

  void _cancelIntent() {
    for (final request in [_current, _desired]) {
      if (request != null && !request.accepted.isCompleted) {
        request.accepted.complete(false);
      }
    }
    _current = _desired = null;
  }

  bool _valid(_AudioRequest request) =>
      !_disposed &&
      !_unavailable &&
      !_muted &&
      _active &&
      request.generation == _generation &&
      identical(_current, request);

  void _startWorker() {
    if (_worker != null || _disposed) {
      return;
    }
    _worker = _drain();
  }

  Future<void> _drain() async {
    try {
      while (_desired != null && !_disposed && !_unavailable) {
        final request = _desired!;
        _desired = null;
        final stopped = await request.stopped;
        if (!_valid(request)) {
          continue;
        }
        if (!stopped) {
          await _poison(OfflineAudioFailure.stopFailed);
          continue;
        }
        if (!await _applyVolume()) {
          if (_valid(request)) {
            _fail(request, OfflineAudioFailure.volumeFailed);
          }
          continue;
        }
        if (!_valid(request)) {
          continue;
        }
        try {
          await _transport.load(request.asset);
          if (!_valid(request)) {
            continue;
          }
          final playback = Future<AudioTransportOutcome>.sync(_transport.play);
          _emit(OfflineAudioStatus.playing, request: request);
          request.accepted.complete(true);
          unawaited(_observePlayback(request, playback));
        } catch (_) {
          if (_valid(request)) {
            _fail(request, OfflineAudioFailure.loadFailed);
          }
        }
      }
    } finally {
      _worker = null;
      if (_desired != null && !_disposed && !_unavailable) {
        _startWorker();
      }
    }
  }

  Future<void> _observePlayback(
      _AudioRequest request, Future<AudioTransportOutcome> playback) async {
    try {
      final outcome = await playback;
      if (!_valid(request)) {
        return;
      }
      _current = null;
      _emit(outcome == AudioTransportOutcome.completed
          ? OfflineAudioStatus.completed
          : OfflineAudioStatus.idle);
      if (!await _requestStop()) {
        await _poison(OfflineAudioFailure.stopFailed);
      }
    } catch (_) {
      if (!_valid(request)) {
        return;
      }
      _fail(request, OfflineAudioFailure.playbackFailed);
      if (!await _requestStop()) {
        await _poison(OfflineAudioFailure.stopFailed);
      }
    }
  }

  void _fail(_AudioRequest request, OfflineAudioFailure failure) {
    if (!request.accepted.isCompleted) {
      request.accepted.complete(false);
    }
    _current = null;
    _emit(OfflineAudioStatus.failed, request: request, failure: failure);
  }

  Future<bool> _requestStop() {
    final pending = _stopping;
    if (pending != null) {
      return pending;
    }
    if (_transportDisposed) {
      return Future.value(true);
    }
    final operation = Future<void>.sync(_transport.stop)
        .then((_) => true, onError: (Object _, StackTrace __) => false);
    _stopping = operation;
    unawaited(operation.then((_) {
      if (identical(_stopping, operation)) {
        _stopping = null;
      }
    }));
    return operation;
  }

  Future<bool> stop({Object? owner}) async {
    if (_disposed || _unavailable) {
      return false;
    }
    if (owner != null && !isCurrentOwner(owner)) {
      return false;
    }
    ++_generation;
    _cancelIntent();
    _emit(_muted
        ? OfflineAudioStatus.muted
        : !_active
            ? OfflineAudioStatus.inactive
            : OfflineAudioStatus.idle);
    final stopped = await _requestStop();
    if (!stopped) {
      await _poison(OfflineAudioFailure.stopFailed);
    }
    return stopped;
  }

  Future<bool> setMuted(bool muted) {
    if (_disposed) {
      return Future.value(false);
    }
    if (_muted == muted) {
      return Future.value(!_unavailable);
    }
    _muted = muted;
    if (_unavailable) {
      _refreshState();
      return Future.value(false);
    }
    if (muted) {
      return stop();
    }
    _emit(_active ? OfflineAudioStatus.idle : OfflineAudioStatus.inactive);
    return Future.value(!_unavailable);
  }

  Future<bool> setActive(bool active) {
    if (_disposed) {
      return Future.value(false);
    }
    if (_active == active) {
      return Future.value(!_unavailable);
    }
    _active = active;
    if (_unavailable) {
      _refreshState();
      return Future.value(false);
    }
    if (!active) {
      return stop();
    }
    _emit(_muted ? OfflineAudioStatus.muted : OfflineAudioStatus.idle);
    return Future.value(!_unavailable);
  }

  Future<bool> setVolume(double volume) async {
    if (!volume.isFinite || volume < 0 || volume > 1) {
      throw ArgumentError.value(
          volume, 'volume', 'Must be finite and within 0..1');
    }
    if (_disposed || _unavailable) {
      return false;
    }
    _volume = volume;
    _refreshState();
    final applied = await _applyVolume();
    if (!applied && !_disposed) {
      final request = _current;
      await stop();
      if (!_unavailable) {
        _emit(OfflineAudioStatus.failed,
            request: request, failure: OfflineAudioFailure.volumeFailed);
      }
    }
    return applied;
  }

  void _refreshState() {
    _state = OfflineAudioState(
        status: _state.status,
        owner: _state.owner,
        asset: _state.asset,
        muted: _muted,
        active: _active,
        volume: _volume,
        failure: _state.failure,
        requestId: _generation);
    _states.add(_state);
  }

  Future<bool> _applyVolume() {
    final complete = Completer<bool>();
    _volumeTail = _volumeTail.then((_) async {
      if (_disposed || _unavailable) {
        complete.complete(false);
        return;
      }
      try {
        // Read the latest value at execution time, so an older queued update
        // cannot restore an earlier, louder volume after a newer choice.
        await _transport.setVolume(_volume);
        complete.complete(true);
      } catch (_) {
        complete.complete(false);
      }
    });
    return complete.future;
  }

  Future<void> _poison(OfflineAudioFailure failure) async {
    if (_disposed || _unavailable) {
      return;
    }
    _unavailable = true;
    ++_generation;
    final request = _current;
    _cancelIntent();
    _emit(OfflineAudioStatus.failed, request: request, failure: failure);
    await _disposeTransport();
  }

  void _emit(OfflineAudioStatus status,
      {_AudioRequest? request, OfflineAudioFailure? failure}) {
    if (_states.isClosed) {
      return;
    }
    _state = OfflineAudioState(
        status: status,
        owner: request?.owner,
        asset: request?.asset,
        muted: _muted,
        active: _active,
        volume: _volume,
        failure: failure,
        requestId: _generation);
    _states.add(_state);
  }

  Future<void> _disposeTransport() => _transportDisposal ??= () async {
        try {
          await _transport.dispose();
        } catch (_) {
          // Disposal still invalidates intent; no replacement player is allocated.
        } finally {
          _transportDisposed = true;
        }
      }();

  Future<void> dispose() => _disposal ??= () async {
        _disposed = true;
        ++_generation;
        _cancelIntent();
        _emit(OfflineAudioStatus.disposed);
        await _requestStop();
        await _disposeTransport();
        await _states.close();
      }();
}

final class _AudioRequest {
  _AudioRequest(this.generation, this.asset, this.owner);
  final int generation;
  final PlayableAudio asset;
  final Object owner;
  final accepted = Completer<bool>();
  late final Future<bool> stopped;
}
