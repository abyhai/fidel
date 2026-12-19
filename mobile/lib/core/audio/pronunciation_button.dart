import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/fidel_icon.dart';
import 'audio_manifest.dart';
import 'audio_preference_scope.dart';
import 'audio_providers.dart';
import 'offline_audio_service.dart';

class PronunciationButton extends ConsumerStatefulWidget {
  const PronunciationButton(
      {super.key, required this.glyph, required this.amharic});
  final String glyph;
  final bool amharic;
  @override
  ConsumerState<PronunciationButton> createState() =>
      _PronunciationButtonState();
}

class _PronunciationButtonState extends ConsumerState<PronunciationButton> {
  late final OfflineAudioService service;
  late final AudioContextController audioContext;
  late final StreamSubscription<OfflineAudioState> subscription;
  Object owner = Object();
  bool soundEnabled = true;
  bool visible = true;

  @override
  void initState() {
    super.initState();
    service = ref.read(offlineAudioServiceProvider);
    audioContext = ref.read(audioContextControllerProvider);
    subscription = service.states.listen((_) {
      if (mounted) setState(() {});
    });
  }

  bool _visibleNow() =>
      AudioVisibilityScope.visibleOf(context) &&
      TickerMode.of(context) &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  void _retireOwner() {
    final previous = owner;
    owner = Object();
    unawaited(service.stop(owner: previous));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = AudioPreferenceScope.soundEnabledOf(context);
    final currentVisibility = _visibleNow();
    if ((soundEnabled && !enabled) || (visible && !currentVisibility)) {
      _retireOwner();
    }
    soundEnabled = enabled;
    visible = currentVisibility;
  }

  @override
  void didUpdateWidget(covariant PronunciationButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.glyph != widget.glyph) _retireOwner();
  }

  bool _allowed(Object capturedOwner, Object generation) =>
      mounted &&
      identical(capturedOwner, owner) &&
      audioContext.accepts(generation) &&
      AudioPreferenceScope.soundEnabledOf(context) &&
      _visibleNow() &&
      service.state.active &&
      !service.state.muted &&
      service.state.status != OfflineAudioStatus.disposed &&
      service.state.failure != OfflineAudioFailure.stopFailed;

  Future<void> _play(PlayableAudio asset, Object capturedOwner,
      Object generation, String glyph) async {
    if (!_allowed(capturedOwner, generation) || widget.glyph != glyph) return;
    final current = ref.read(pronunciationCatalogProvider).playableFor(glyph);
    if (current == null ||
        current.assetId != asset.assetId ||
        current.sha256 != asset.sha256 ||
        current.contentVersion != asset.contentVersion ||
        current.bundledAssetPath != asset.bundledAssetPath) {
      return;
    }
    final state = service.state;
    if (service.isCurrentOwner(capturedOwner) &&
        (state.status == OfflineAudioStatus.loading ||
            state.status == OfflineAudioStatus.playing)) {
      return;
    }
    await service.play(current, owner: capturedOwner);
  }

  void _stop(Object capturedOwner, Object generation) {
    if (!_allowed(capturedOwner, generation)) return;
    unawaited(service.stop(owner: capturedOwner));
  }

  @override
  void dispose() {
    unawaited(subscription.cancel());
    unawaited(service.stop(owner: owner));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asset =
        ref.watch(pronunciationCatalogProvider).playableFor(widget.glyph);
    final state = service.state;
    final current = service.isCurrentOwner(owner);
    final loading = current && state.status == OfflineAudioStatus.loading;
    final playing = current && state.status == OfflineAudioStatus.playing;
    final failed = state.status == OfflineAudioStatus.failed &&
        (current || state.failure == OfflineAudioFailure.stopFailed);
    final unavailable = state.status == OfflineAudioStatus.disposed ||
        state.failure == OfflineAudioFailure.stopFailed;
    final enabled =
        AudioPreferenceScope.soundEnabledOf(context) && !state.muted;
    final canPlay = asset != null &&
        enabled &&
        _visibleNow() &&
        state.active &&
        !loading &&
        !unavailable;
    final capturedOwner = owner;
    final generation = audioContext.generation;
    final glyph = widget.glyph;
    final am = widget.amharic;
    return Semantics(
      liveRegion: true,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        OutlinedButton.icon(
          onPressed: !canPlay
              ? null
              : playing
                  ? () => _stop(capturedOwner, generation)
                  : () => _play(asset, capturedOwner, generation, glyph),
          icon: FidelIcon(playing ? FidelIconType.close : FidelIconType.sound),
          label: Text(loading
              ? (FidelStrings(am).message('s_cf6006bcaad8'))
              : playing
                  ? (FidelStrings(am).message('s_b21946a46378'))
                  : (FidelStrings(am).message('s_96c0329304b4'))),
        ),
        if (asset == null) Text(FidelStrings(am).message('s_75ed02b8176d')),
        if (!enabled) Text(FidelStrings(am).message('s_a80e75638c16')),
        if (failed)
          Text(state.failure == OfflineAudioFailure.stopFailed
              ? (FidelStrings(am).message('s_5caf9b5a4f7d'))
              : (FidelStrings(am).message('s_293772a60392'))),
      ]),
    );
  }
}
