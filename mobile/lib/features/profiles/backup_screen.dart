import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/profiles/learning_archive.dart';
import '../../core/storage/profile_providers.dart';

/// Reached only from unlocked Family controls. Explicit clipboard export keeps
/// this offline and dependency-free; the OS clipboard is outside app deletion.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final input = TextEditingController();
  bool busy = false;
  String? notice;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  bool get am =>
      ref.read(journeyProvider).snapshot?.preferences.language ==
      AppLanguage.am;
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(am).message(key, args);
  Future<void> export() async {
    if (busy || ref.read(learningStorageBusyProvider)) return;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      final repository = await ref.read(profileRepositoryProvider.future);
      if (repository is! LearningArchiveRepository) {
        throw StateError('Unavailable');
      }
      final archive =
          await (repository as LearningArchiveRepository).exportArchive();
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: archive.encode()));
      if (mounted) {
        setState(() => notice = tr('s_2cb972dbc1a4'));
      }
    } catch (_) {
      if (mounted) {
        setState(() => notice = tr('s_5bcad4884d3e'));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> restore() async {
    if (busy || ref.read(learningStorageBusyProvider)) return;
    LearningArchive archive;
    try {
      archive = LearningArchive.decode(input.text);
    } catch (_) {
      setState(() => notice = tr('s_68c965dcc094'));
      return;
    }
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                scrollable: true,
                title: Text(tr('s_f1288fc9f1b5')),
                content: Text(
                    tr('s_d1ca63454db7', [archive.journey.profiles.length])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(tr('s_6ea67784d086'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(tr('s_6e0e4ef05d3e')))
                ]));
    if (!mounted ||
        confirmed != true ||
        ref.read(learningStorageBusyProvider)) {
      return;
    }
    setState(() {
      busy = true;
      notice = null;
    });
    final saved = await ref.read(journeyProvider.notifier).restore(archive);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      setState(() {
        busy = false;
        notice = tr('s_66d10b178d13');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(journeyProvider);
    final disabled = busy || ref.watch(learningStorageBusyProvider);
    return Scaffold(
        appBar: AppBar(title: Text(tr('s_6f6ec9a01e47'))),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Text(tr('s_ff980ff00bfc')),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: disabled ? null : export,
              child: Text(tr('s_932cc500fd4f'))),
          const SizedBox(height: 24),
          TextField(
              controller: input,
              enabled: !disabled,
              minLines: 4,
              maxLines: 8,
              maxLength: LearningArchive.maximumBytes,
              decoration: InputDecoration(
                  counterText: '', labelText: tr('s_7f968ca4a8e6'))),
          OutlinedButton(
              onPressed: disabled ? null : restore,
              child: Text(tr('s_dde42b70a3b4'))),
          if (notice != null) Semantics(liveRegion: true, child: Text(notice!)),
          if (busy) const Center(child: CircularProgressIndicator()),
        ]));
  }
}
