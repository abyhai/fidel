import 'package:flutter/material.dart';
import '../design/fidel_icon.dart';
import 'package:just_audio/just_audio.dart';
import 'pronunciation_catalog.dart';
import 'audio_preference_scope.dart';

class PronunciationButton extends StatefulWidget {
  const PronunciationButton(
      {super.key, required this.glyph, required this.amharic});
  final String glyph;
  final bool amharic;
  @override
  State<PronunciationButton> createState() => _PronunciationButtonState();
}

class _PronunciationButtonState extends State<PronunciationButton> {
  AudioPlayer? _player;
  bool _busy = false;
  bool _failed = false;
  int _generation = 0;
  bool _soundEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = AudioPreferenceScope.soundEnabledOf(context);
    if (_soundEnabled && !enabled) {
      _generation++;
      _player?.dispose();
      _player = null;
      _busy = false;
      _failed = false;
    }
    _soundEnabled = enabled;
  }

  @override
  void didUpdateWidget(covariant PronunciationButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.glyph != widget.glyph) {
      _generation++;
      final player = _player;
      _player = null;
      _busy = false;
      _failed = false;
      player?.dispose();
    }
  }

  Future<void> _play(String asset) async {
    if (_busy || !_soundEnabled) return;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final player = _player ??= AudioPlayer();
      await player.setAsset(asset);
      if (!mounted || generation != _generation) return;
      await player.play();
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _failed = true);
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _generation++;
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asset = const PronunciationCatalog().assetFor(widget.glyph);
    final am = widget.amharic;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      OutlinedButton.icon(
        onPressed: asset == null || _busy || !_soundEnabled
            ? null
            : () => _play(asset),
        icon: const FidelIcon(FidelIconType.sound),
        label: Text(am ? 'አዳምጥ' : 'Listen'),
      ),
      if (asset == null) Text(am ? 'ድምፅ በቅርቡ' : 'Recording coming soon'),
      if (!_soundEnabled) Text(am ? 'ድምፅ ጠፍቷል' : 'Sound is off'),
      if (_failed) Text(am ? 'እንደገና ሞክር' : 'Audio unavailable. Try again.'),
    ]);
  }
}
