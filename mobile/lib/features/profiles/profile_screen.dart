import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/fidel_status_panel.dart';
import '../../core/profiles/child_profile.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';
import '../../core/grownups/grown_up_gate.dart';
import '../journey/companion_picker.dart';
import '../games/learner_switch_notice.dart';
import '../games/learner_switch_providers.dart';
import 'learning_report_screen.dart';
import 'backup_screen.dart';
import '../teacher/teacher_screen.dart';

export '../../core/journey/journey_controller.dart' show activeChildProvider;

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool busy = false;
  final switchNoticeKey = GlobalKey();
  FamilySwitchRequesterLease? requester;
  bool get saving =>
      busy ||
      ref.read(learningStorageBusyProvider) ||
      ref.read(learnerSwitchStateProvider).request != null;
  bool unlocked = false;
  String? error;
  bool get amharic =>
      ref.read(journeyProvider).snapshot?.preferences.language ==
      AppLanguage.am;
  String tr(String en, String am) => amharic ? am : en;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    requester ??= ref
        .read(familySwitchRequesterRegistryProvider)
        .register(context, FamilySwitchRequesterRole.family);
  }

  @override
  void dispose() {
    requester?.close();
    super.dispose();
  }

  Future<void> selectLearner(String id, Object token) async {
    if (saving ||
        !ref.read(familySwitchRequesterRegistryProvider).isCurrent(token)) {
      return;
    }
    setState(() => error = null);
    final coordinator = ref.read(learnerSwitchCoordinatorProvider);
    final saved = await coordinator.request(id, requester: token);
    if (!mounted ||
        !ref.read(familySwitchRequesterRegistryProvider).isCurrent(token)) {
      return;
    }
    final request = coordinator.state.request;
    if (request != null && coordinator.isRequestFor(request, token)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !ref.read(familySwitchRequesterRegistryProvider).isCurrent(token) ||
            !identical(coordinator.state.request, request)) {
          return;
        }
        final notice = switchNoticeKey.currentContext;
        if (notice != null) {
          Scrollable.ensureVisible(notice, alignment: 0);
        }
      });
    }
    if (!saved && coordinator.state.request == null) {
      setState(() => error = coordinator.state.selectionCommitted
          ? tr(
              'Your learner choice was saved. Return to the selected explorer.',
              'የተጫዋች ምርጫህ ተቀምጧል። ወደ ተመረጠው ተጫዋች ተመለስ።')
          : tr('Unable to open this learner. Please retry.',
              'መለያውን መክፈት አልተቻለም። እንደገና ይሞክሩ።'));
    }
  }

  Future<void> save(
      List<ChildProfile> Function(List<ChildProfile>) change) async {
    if (!unlocked || saving) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final saved = await ref.read(journeyProvider.notifier).profiles(change);
      if (!mounted) return;
      if (!saved) {
        setState(() => error = tr('Unable to save profiles. Please retry.',
            'መለያዎቹን ማስቀመጥ አልተቻለም። እንደገና ይሞክሩ።'));
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Unable to save profiles. Please retry.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> add() async {
    if (saving) return;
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
    if (saving) return;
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

  Future<void> editAge(ChildProfile profile) async {
    if (!unlocked || saving) return;
    final age = await showDialog<AgeBand>(
        context: context,
        builder: (context) => SimpleDialog(
                title: Text(tr('Choose age group', 'የዕድሜ ቡድን ይምረጡ')),
                children: [
                  for (final band in AgeBand.values)
                    SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, band),
                        child: Text(ageLabel(band)))
                ]));
    if (!mounted || age == null) return;
    await save((profiles) => [
          for (final p in profiles)
            p.id == profile.id ? ChildProfile(id: p.id, ageBand: age) : p
        ]);
  }

  static String ageLabel(AgeBand band) => switch (band) {
        AgeBand.toddler => 'Ages 2–3',
        AgeBand.preschool => 'Ages 4–5',
        AgeBand.earlyReader => 'Ages 6–7',
      };

  @override
  Widget build(BuildContext context) {
    ref.watch(learningStorageBusyProvider);
    final switchState = ref.watch(learnerSwitchStateProvider);
    ref.watch(familySwitchRequesterRegistryProvider);
    final journey = ref.watch(journeyProvider);
    final snapshot = journey.snapshot;
    final AsyncValue<List<ChildProfile>> profiles = snapshot != null
        ? AsyncData(snapshot.profiles)
        : journey.failure != null
            ? AsyncError(StateError('Storage unavailable'), StackTrace.empty)
            : const AsyncLoading();
    final active = ref.watch(activeChildProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Family profiles', 'የቤተሰብ መለያዎች'))),
      body: profiles.when(
        loading: () => FidelStatusPanel(
            message: tr('Opening saved profiles…', 'የተቀመጡ መለያዎችን በመክፈት ላይ…'),
            loading: true),
        error: (error, stack) => FidelStatusPanel(
          message: tr(
              'Learning data could not be opened. Your saved data has not been reset.',
              'የመማር መረጃን መክፈት አልተቻለም። የተቀመጠው መረጃ አልተሰረዘም።'),
          action: FilledButton(
            onPressed: () {
              ref.read(journeyProvider.notifier).retry();
            },
            child: Text(tr('Retry loading profiles', 'መለያዎችን እንደገና ክፈት')),
          ),
        ),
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
                    LearnerSwitchNotice(
                        key: switchNoticeKey,
                        requester: requester?.token,
                        amharic: amharic),
                    if (busy ||
                        ref.watch(learningStorageBusyProvider) ||
                        switchState.phase == LearnerSwitchPhase.retiring ||
                        switchState.phase == LearnerSwitchPhase.selecting) ...[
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
                      GrownUpGate(
                          amharic: amharic,
                          onUnlocked: () => setState(() {
                                unlocked = true;
                                error = null;
                              }))
                    else ...[
                      _preferences(journey),
                      OutlinedButton(
                          onPressed: saving
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => const TeacherScreen())),
                          child: Text(tr('Teacher Academy', 'የአስተማሪ አካዳሚ'))),
                      OutlinedButton(
                          onPressed: saving
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => const BackupScreen())),
                          child: Text(tr(
                              'Local backup and restore', 'የአካባቢ ቅጂና መመለስ'))),
                      const SizedBox(height: 4),
                      FilledButton.icon(
                          onPressed: saving || items.length >= 8 ? null : add,
                          icon: const FidelIcon(FidelIconType.people,
                              size: 20, color: Colors.white),
                          label: const Text('Add child profile')),
                      const SizedBox(height: 4),
                      TextButton.icon(
                          onPressed: saving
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

  Widget _preferences(JourneyState state) {
    final preferences = state.snapshot!.preferences;
    Future<void> save(AppPreferencesPatch patch) async {
      if (saving) return;
      final saved = await ref.read(journeyProvider.notifier).preferences(patch);
      if (mounted) {
        setState(() => error = saved
            ? null
            : tr('Unable to save your choice. Please retry.',
                'ምርጫውን ማስቀመጥ አልተቻለም።'));
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      Text(tr('A comfortable adventure', 'ምቹ ጉዞ'),
          style: Theme.of(context).textTheme.titleLarge),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: preferences.language == AppLanguage.am,
          onChanged: saving
              ? null
              : (value) => save(AppPreferencesPatch(
                  language: value ? AppLanguage.am : AppLanguage.en)),
          title: Text(tr('Amharic', 'አማርኛ'))),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: preferences.soundEnabled,
          onChanged: saving
              ? null
              : (value) => save(AppPreferencesPatch(soundEnabled: value)),
          title: Text(tr('Sound', 'ድምፅ')),
          subtitle: Text(tr('Pronunciation recordings are coming later.',
              'የአነባበብ ድምፆች በቅርቡ ይጨመራሉ።'))),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: preferences.reduceMotion,
          onChanged: saving
              ? null
              : (value) => save(AppPreferencesPatch(reduceMotion: value)),
          title: Text(tr('Gentler motion', 'እንቅስቃሴ ይቀንስ')),
          subtitle: Text(tr(
              'Your device’s reduced motion setting is always respected.',
              'የመሣሪያው የእንቅስቃሴ ቅንብር ሁልጊዜ ይከበራል።'))),
      if (state.failure != null)
        TextButton(
            onPressed: saving
                ? null
                : () => ref.read(journeyProvider.notifier).retry(),
            child: Text(tr('Reload saved choices', 'የተቀመጡ ምርጫዎችን እንደገና ክፈት'))),
      const SizedBox(height: 16),
    ]);
  }

  Widget _profileCard(ChildProfile profile, int index, bool selected) {
    final token = requester?.token;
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
              onTap: saving || token == null
                  ? null
                  : () => selectLearner(profile.id, token),
              trailing: unlocked
                  ? IconButton(
                      tooltip: 'Delete Explorer ${index + 1}',
                      onPressed: saving ? null : () => remove(profile),
                      icon: const FidelIcon(FidelIconType.delete,
                          size: 22, color: FidelColors.muted))
                  : selected
                      ? const FidelIcon(FidelIconType.check,
                          size: 22, color: FidelColors.primary)
                      : null,
            ),
            if (unlocked)
              TextButton(
                  onPressed: saving ? null : () => editAge(profile),
                  child: Text(tr('Edit age group: Explorer ${index + 1}',
                      'የዕድሜ ቡድን ቀይር፦ ተጫዋች ${index + 1}'))),
            if (unlocked)
              Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  child: CompanionPicker(
                      amharic: amharic,
                      selected: ref
                          .watch(journeyProvider)
                          .snapshot
                          ?.learnerPreferences[profile.id]
                          ?.companion,
                      enabled: !saving && !ref.watch(journeyProvider).busy,
                      onSelected: (companion) async {
                        if (saving) return;
                        final saved = await ref
                            .read(journeyProvider.notifier)
                            .companion(profile.id, companion);
                        if (mounted) {
                          setState(() => error = saved
                              ? null
                              : tr('Unable to save your choice. Please retry.',
                                  'ምርጫውን ማስቀመጥ አልተቻለም።'));
                        }
                      })),
            if (unlocked)
              Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: TextButton(
                      onPressed: saving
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
}
