import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'just_audio_transport.dart';
import 'offline_audio_service.dart';
import 'pronunciation_catalog.dart';

final pronunciationCatalogProvider =
    Provider<PronunciationCatalog>((ref) => const PronunciationCatalog());

/// One lazy transport for the application, including retained tabs and routes.
final offlineAudioServiceProvider = Provider<OfflineAudioService>((ref) {
  final service = OfflineAudioService(transport: JustAudioTransport());
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});

final audioContextControllerProvider = Provider<AudioContextController>((ref) {
  final controller = AudioContextController(
      ref.watch(offlineAudioServiceProvider), WidgetsBinding.instance);
  ref.onDispose(controller.dispose);
  return controller;
});

/// Ephemeral cancellation context only; contains no learner identity/history.
/// A captured callback cannot restart playback after its context was replaced.
class AudioContextController with WidgetsBindingObserver {
  AudioContextController(this.service, this.binding) {
    navigatorObserver = _AudioNavigationObserver(this);
    binding.addObserver(this);
    final initial = binding.lifecycleState;
    if (initial != null && initial != AppLifecycleState.resumed) {
      unawaited(service.setActive(false));
    }
  }

  final OfflineAudioService service;
  final WidgetsBinding binding;
  late final NavigatorObserver navigatorObserver;
  Object _generation = Object();
  bool _disposed = false;
  Object get generation => _generation;

  bool accepts(Object generation) =>
      !_disposed && identical(generation, _generation);

  void contextChanged() {
    if (_disposed) return;
    _generation = Object();
    unawaited(service.stop());
  }

  void setSoundEnabled(bool enabled) {
    if (_disposed || service.state.muted == !enabled) return;
    _generation = Object();
    unawaited(service.setMuted(!enabled));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed) return;
    _generation = Object();
    unawaited(service.setActive(state == AppLifecycleState.resumed));
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation = Object();
    binding.removeObserver(this);
    unawaited(service.stop());
  }
}

class _AudioNavigationObserver extends NavigatorObserver {
  _AudioNavigationObserver(this.controller);
  final AudioContextController controller;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      controller.contextChanged();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      controller.contextChanged();
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      controller.contextChanged();
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      controller.contextChanged();
}
