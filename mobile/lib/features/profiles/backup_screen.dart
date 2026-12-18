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
  String tr(String en, String am) => this.am ? am : en;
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
        setState(() => notice = tr(
            'Backup copied. Save it somewhere private; your clipboard may be shared by your operating system.',
            'ቅጂው ተቀድቷል። በግል ቦታ ያስቀምጡት፤ የመሣሪያው ቅንጥብ ሰሌዳ ሊጋራ ይችላል።'));
      }
    } catch (_) {
      if (mounted) {
        setState(() => notice = tr(
            'Backup could not be copied. Saved learning is unchanged.',
            'ቅጂውን መቅዳት አልተቻለም። የተቀመጠው መረጃ አልተቀየረም።'));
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
      setState(() => notice = tr(
          'Invalid or unsupported backup. Nothing was restored.',
          'ቅጂው ትክክል አይደለም ወይም አይደገፍም። ምንም አልተመለሰም።'));
      return;
    }
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(
                    tr('Replace all local learners?', 'ሁሉንም የአካባቢ መለያዎች ይተኩ?')),
                content: Text(tr(
                    'This restores ${archive.journey.profiles.length} learners and replaces current learning. Unfinished activities and detailed history will be removed. Keep a backup of this device first.',
                    '${archive.journey.profiles.length} መለያዎችን ይመልሳል። ያልተጠናቀቁ ተግባራትና ዝርዝር ታሪክ ይወገዳሉ። መጀመሪያ የዚህን መሣሪያ ቅጂ ያስቀምጡ።')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(tr('Cancel', 'ይቅር'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(tr('Replace and restore', 'ተክተው ይመልሱ')))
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
        notice = tr(
            'Restore failed. Retry loading saved data before continuing.',
            'መመለስ አልተቻለም። ከመቀጠልዎ በፊት የተቀመጠውን መረጃ እንደገና ይክፈቱ።');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(journeyProvider);
    final disabled = busy || ref.watch(learningStorageBusyProvider);
    return Scaffold(
        appBar:
            AppBar(title: Text(tr('Local learning backup', 'የአካባቢ መረጃ ቅጂ'))),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Text(tr(
              'Summary backup includes all local learners, age groups, settings, cumulative learning and achievements. It excludes purchases and detailed sessions. It is unencrypted text; share only with someone you trust.',
              'ቅጂው መለያዎችን፣ የዕድሜ ቡድኖችን፣ ቅንብሮችንና የመማር ድምሮችን ያካትታል። ግዢዎችንና ዝርዝር ታሪክን አያካትትም። ያልተመሰጠረ ጽሑፍ ነው፤ ለሚያምኑት ሰው ብቻ ያጋሩ።')),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: disabled ? null : export,
              child: Text(tr('Copy summary backup', 'የድምር ቅጂ ቅዳ'))),
          const SizedBox(height: 24),
          TextField(
              controller: input,
              enabled: !disabled,
              minLines: 4,
              maxLines: 8,
              maxLength: LearningArchive.maximumBytes,
              decoration: InputDecoration(
                  counterText: '',
                  labelText: tr(
                      'Paste backup text to restore', 'ለመመለስ የቅጂ ጽሑፍ ይለጥፉ'))),
          OutlinedButton(
              onPressed: disabled ? null : restore,
              child: Text(tr('Review restore', 'መመለስን ይገምግሙ'))),
          if (notice != null) Semantics(liveRegion: true, child: Text(notice!)),
          if (busy) const Center(child: CircularProgressIndicator()),
        ]));
  }
}
