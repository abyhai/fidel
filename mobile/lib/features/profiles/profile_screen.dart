import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  Future<void> save(List<ChildProfile> Function(List<ChildProfile>) change) async {
    if (!unlocked || busy) return;
    setState(() { busy = true; error = null; });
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
      if (mounted) setState(() => error = 'Unable to save profiles. Please retry.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> add() async {
    final age = await showDialog<AgeBand>(context: context, builder: (context) =>
      SimpleDialog(title: const Text('Choose age group'), children: [
        for (final band in AgeBand.values)
          SimpleDialogOption(onPressed: () => Navigator.pop(context, band),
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
    final confirmed = await showDialog<bool>(context: context, builder: (context) =>
      AlertDialog(title: const Text('Delete this profile?'),
        content: const Text('All learning progress for this child will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ]));
    if (!mounted || confirmed != true) return;
    await save((profiles) => profiles.where((p) => p.id != profile.id).toList());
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
        error: (error, stack) => Center(child: FilledButton(
          onPressed: () => ref.invalidate(childProfilesProvider), child: const Text('Retry loading profiles'))),
        data: (items) => ListView(padding: const EdgeInsets.all(16), children: [
          if (error != null) Text(error!),
          for (var i = 0; i < items.length; i++)
            Card(child: ListTile(
              title: Text('Explorer ${i + 1}'),
              subtitle: Text(ageLabel(items[i].ageBand)),
              selected: active == items[i].id,
              onTap: busy ? null : () => ref.read(activeChildProvider.notifier).state = items[i].id,
              trailing: unlocked ? IconButton(
                tooltip: 'Delete Explorer ${i + 1}',
                onPressed: busy ? null : () => remove(items[i]),
                icon: const Icon(Icons.delete_outline)) : null,
            )),
          if (unlocked) ...[
            for (var i = 0; i < items.length; i++)
              OutlinedButton(onPressed: busy ? null : () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => LearningReportScreen(profileId: items[i].id))),
                child: Text('Learning report: Explorer ${i + 1}')),
          ],
          if (!unlocked) ...[
            const Text('Grown-ups: what is 7 + 5?'),
            Wrap(spacing: 8, children: [
              for (final answer in [10, 12, 14])
                OutlinedButton(onPressed: () => setState(() {
                  unlocked = answer == 12;
                  error = unlocked ? null : 'Please try again.';
                }), child: Text('$answer')),
            ]),
          ] else ...[
            FilledButton(onPressed: busy || items.length >= 8 ? null : add,
              child: const Text('Add child profile')),
            TextButton(onPressed: busy ? null : () => setState(() => unlocked = false),
              child: const Text('Lock grown-up controls')),
          ],
        ]),
      ),
    );
  }
}
