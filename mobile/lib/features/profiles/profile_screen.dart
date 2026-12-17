import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/profiles/child_profile.dart';
import '../../core/storage/profile_providers.dart';
import 'learning_report_screen.dart';

final activeChildProvider = StateProvider<String?>((ref) => null);

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool busy = false;
  bool unlocked = false;
  String? error;

  Future<void> save(
      List<ChildProfile> Function(List<ChildProfile>) change) async {
    if (!unlocked || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final repo = await ref.read(profileRepositoryProvider.future);
      final next = change(await repo.load());
      await repo.replaceAll(next);
      if (!mounted) return;
      final active = ref.read(activeChildProvider);
      if (!next.any((p) => p.id == active)) {
        ref.read(activeChildProvider.notifier).state = next.firstOrNull?.id;
      }
      ref.invalidate(childProfilesProvider);
    } catch (_) {
      if (mounted) {
        ref.invalidate(profileRepositoryProvider);
        setState(() => error = 'Unable to save profiles. Please retry.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> add() async {
    final age = await showDialog<AgeBand>(
        context: context,
        builder: (context) =>
            SimpleDialog(title: const Text('Choose age group'), children: [
              for (final band in AgeBand.values)
                SimpleDialogOption(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 18),
                    onPressed: () => Navigator.pop(context, band),
                    child: Text(ageLabel(band))),
            ]));
    if (!mounted || age == null) return;
    await save((profiles) {
      if (profiles.length >= 8) throw StateError('Profile limit');
      final id = 'explorer-${DateTime.now().microsecondsSinceEpoch}';
      return [...profiles, ChildProfile(id: id, ageBand: age)];
    });
  }

  Future<void> remove(ChildProfile profile) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Delete this profile?'),
                content: const Text(
                    'This removes the learner and their learning from this app on this device. Manage device backups separately in your device settings.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete')),
                ]));
    if (!mounted || confirmed != true) return;
    await save(
        (profiles) => profiles.where((p) => p.id != profile.id).toList());
  }

  static String ageLabel(AgeBand band) => switch (band) {
        AgeBand.toddler => 'Ages 2–3',
        AgeBand.preschool => 'Ages 4–5',
        AgeBand.earlyReader => 'Ages 6–7',
      };

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(childProfilesProvider);
    final active = ref.watch(activeChildProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Family profiles')),
      body: profiles.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
            child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Semantics(
                liveRegion: true,
                child: const Text(
                  'Learning data could not be opened. Your saved data has not been reset.',
                  textAlign: TextAlign.center,
                )),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                ref.invalidate(profileRepositoryProvider);
                ref.invalidate(childProfilesProvider);
              },
              child: const Text('Retry loading profiles'),
            ),
          ]),
        )),
        data: (items) => ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            Center(
                child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('GROW TOGETHER',
                        style: TextStyle(
                            color: FidelColors.primary,
                            fontSize: 11,
                            letterSpacing: 1.8,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text('Every little explorer,\ntheir own adventure.',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    const Text(
                        'Choose who’s playing. Each child has a separate learning journey.',
                        style: TextStyle(color: FidelColors.muted)),
                    if (kIsWeb) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Browser development preview. Profiles are saved in this browser, separately from the mobile app. Clearing site data can remove them. Use demonstration profiles here.',
                        style:
                            TextStyle(fontSize: 12, color: FidelColors.muted),
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (busy) ...[
                      const LinearProgressIndicator(),
                      const SizedBox(height: 12),
                    ],
                    if (error != null) ...[
                      Semantics(
                          liveRegion: true,
                          child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: FidelColors.peach,
                                  borderRadius: BorderRadius.circular(16)),
                              child: Text(error!,
                                  style: const TextStyle(
                                      color: FidelColors.primary)))),
                      const SizedBox(height: 12),
                    ],
                    if (items.isEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                            color: FidelColors.paper,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: FidelColors.border)),
                        child: const Row(children: [
                          FidelIcon(FidelIconType.leaf,
                              size: 28, color: FidelColors.primary),
                          SizedBox(width: 16),
                          Expanded(
                              child: Text(
                                  'A fresh start awaits. Unlock the grown-up controls to add your first explorer.')),
                        ]),
                      ),
                      const SizedBox(height: 18),
                    ],
                    for (var i = 0; i < items.length; i++) ...[
                      _profileCard(items[i], i, active == items[i].id),
                      const SizedBox(height: 12),
                    ],
                    if (!unlocked)
                      _gate(context)
                    else ...[
                      const SizedBox(height: 4),
                      FilledButton.icon(
                          onPressed: busy || items.length >= 8 ? null : add,
                          icon: const FidelIcon(FidelIconType.people,
                              size: 20, color: Colors.white),
                          label: const Text('Add child profile')),
                      const SizedBox(height: 4),
                      TextButton.icon(
                          onPressed: busy
                              ? null
                              : () => setState(() => unlocked = false),
                          icon: const FidelIcon(FidelIconType.lock,
                              size: 17, color: FidelColors.primary),
                          label: const Text('Lock grown-up controls')),
                    ],
                    const SizedBox(height: 18),
                    const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FidelIcon(FidelIconType.heart,
                              size: 17, color: FidelColors.muted),
                          SizedBox(width: 8),
                          Expanded(
                              child: Text(
                                  'Profiles and learning records stay on this device.',
                                  style: TextStyle(
                                      fontSize: 12, color: FidelColors.muted))),
                        ]),
                  ]),
            )),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(ChildProfile profile, int index, bool selected) {
    final color =
        [FidelColors.mint, FidelColors.peach, FidelColors.lavender][index % 3];
    return Semantics(
        selected: selected,
        child: Container(
          decoration: BoxDecoration(
              color: FidelColors.paper,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                  color: selected ? FidelColors.primary : FidelColors.border,
                  width: selected ? 1.5 : 1)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24)),
              leading: ExcludeSemantics(
                  child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(16)),
                      child: Text(['ሀ', 'ለ', 'መ', 'በ'][index % 4],
                          style: const TextStyle(
                              fontSize: 28, color: FidelColors.primary)))),
              title: Text('Explorer ${index + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                      '${ageLabel(profile.ageBand)}${selected ? ' · Playing now' : ''}',
                      style: const TextStyle(
                          fontSize: 12, color: FidelColors.muted))),
              onTap: busy
                  ? null
                  : () =>
                      ref.read(activeChildProvider.notifier).state = profile.id,
              trailing: unlocked
                  ? IconButton(
                      tooltip: 'Delete Explorer ${index + 1}',
                      onPressed: busy ? null : () => remove(profile),
                      icon: const FidelIcon(FidelIconType.delete,
                          size: 22, color: FidelColors.muted))
                  : selected
                      ? const FidelIcon(FidelIconType.check,
                          size: 22, color: FidelColors.primary)
                      : null,
            ),
            if (unlocked)
              Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: TextButton(
                      onPressed: busy
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => LearningReportScreen(
                                      profileId: profile.id))),
                      child: Align(
                          alignment: Alignment.centerLeft,
                          child:
                              Text('Learning report: Explorer ${index + 1}')))),
          ]),
        ));
  }

  Widget _gate(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: FidelColors.peach, borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            FidelIcon(FidelIconType.lock, size: 20, color: FidelColors.primary),
            SizedBox(width: 10),
            Expanded(
                child: Text('A moment for grown-ups',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: FidelColors.primary))),
          ]),
          const SizedBox(height: 10),
          const Text('Grown-ups: what is 7 + 5?'),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final answer in [10, 12, 14])
              OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(64, 52),
                      backgroundColor: FidelColors.paper,
                      side: const BorderSide(color: FidelColors.border)),
                  onPressed: () => setState(() {
                        unlocked = answer == 12;
                        error = unlocked ? null : 'Please try again.';
                      }),
                  child: Text('$answer')),
          ]),
        ]),
      );
}
