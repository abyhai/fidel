import 'package:fidel_kids/core/localization/fidel_strings.dart';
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
import 'lifetime_access_screen.dart';
import 'local_data_screen.dart';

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
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(amharic).message(key, args);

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
          ? tr('s_45dc8ca16be4')
          : tr('s_12607b6f1012'));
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
        setState(() => error = tr('s_88d33b2c20c1'));
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = tr('s_88d33b2c20c1'));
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
            SimpleDialog(title: Text(tr('s_56a1e75a982f')), children: [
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
                scrollable: true,
                title: Text(tr('s_b4503df74006')),
                content: Text(tr('s_b8af94a8fc81')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(tr('s_6ea67784d086'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(tr('s_f9e830ee453a'))),
                ]));
    if (!mounted || confirmed != true) return;
    await save(
        (profiles) => profiles.where((p) => p.id != profile.id).toList());
  }

  Future<void> editAge(ChildProfile profile) async {
    if (!unlocked || saving) return;
    final age = await showDialog<AgeBand>(
        context: context,
        builder: (context) =>
            SimpleDialog(title: Text(tr('s_56a1e75a982f')), children: [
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

  String ageLabel(AgeBand band) => switch (band) {
        AgeBand.toddler => tr('s_309bcc4f0a95'),
        AgeBand.preschool => tr('s_91073a12e280'),
        AgeBand.earlyReader => tr('s_80510adb4a8c'),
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
      appBar: AppBar(title: Text(tr('s_3198ef0f1082'))),
      body: profiles.when(
        loading: () =>
            FidelStatusPanel(message: tr('s_7f607ef4875e'), loading: true),
        error: (error, stack) => FidelStatusPanel(
          message: tr('s_75c218923a2d'),
          action: FilledButton(
            onPressed: () {
              ref.read(journeyProvider.notifier).retry();
            },
            child: Text(tr('s_b87dc11bc423')),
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
                    Text(tr('s_2f9c42e6f1d7'),
                        style: TextStyle(
                            color: FidelColors.primary,
                            fontSize: 11,
                            letterSpacing: 1.8,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(tr('s_e5c4512072db'),
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(tr('s_fa9129334fc6'),
                        style: TextStyle(color: FidelColors.muted)),
                    if (kIsWeb) ...[
                      const SizedBox(height: 12),
                      Text(
                        tr('s_70e22039616f'),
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
                        child: Row(children: [
                          FidelIcon(FidelIconType.leaf,
                              size: 28, color: FidelColors.primary),
                          SizedBox(width: 16),
                          Expanded(child: Text(tr('s_69c784a06c55'))),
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
                                      builder: (_) => const LocalDataScreen())),
                          child: Text(tr('privacy.title'))),
                      OutlinedButton(
                          onPressed: saving
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const LifetimeAccessScreen())),
                          child: Text(tr('purchase.title'))),
                      OutlinedButton(
                          onPressed: saving
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => const TeacherScreen())),
                          child: Text(tr('s_fae2d32edd34'))),
                      OutlinedButton(
                          onPressed: saving
                              ? null
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => const BackupScreen())),
                          child: Text(tr('s_81029a0dfb99'))),
                      const SizedBox(height: 4),
                      FilledButton.icon(
                          onPressed: saving || items.length >= 8 ? null : add,
                          icon: const FidelIcon(FidelIconType.people,
                              size: 20, color: Colors.white),
                          label: Text(tr('s_5c940f0518bc'))),
                      const SizedBox(height: 4),
                      TextButton.icon(
                          onPressed: saving
                              ? null
                              : () => setState(() => unlocked = false),
                          icon: const FidelIcon(FidelIconType.lock,
                              size: 17, color: FidelColors.primary),
                          label: Text(tr('s_c13e76a55fab'))),
                    ],
                    const SizedBox(height: 18),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FidelIcon(FidelIconType.heart,
                              size: 17, color: FidelColors.muted),
                          SizedBox(width: 8),
                          Expanded(
                              child: Text(tr('s_5327e4145974'),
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
        setState(() => error = saved ? null : tr('s_42e82f76ebac'));
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      Text(tr('s_a0d0d42f8f3d'), style: Theme.of(context).textTheme.titleLarge),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: preferences.language == AppLanguage.am,
          onChanged: saving
              ? null
              : (value) => save(AppPreferencesPatch(
                  language: value ? AppLanguage.am : AppLanguage.en)),
          title: Text(tr('s_9618d03b92d1'))),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: preferences.soundEnabled,
          onChanged: saving
              ? null
              : (value) => save(AppPreferencesPatch(soundEnabled: value)),
          title: Text(tr('s_fa4ab421984b')),
          subtitle: Text(tr('s_603b1e8ee9f5'))),
      SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: preferences.reduceMotion,
          onChanged: saving
              ? null
              : (value) => save(AppPreferencesPatch(reduceMotion: value)),
          title: Text(tr('s_79c3ebdaba5d')),
          subtitle: Text(tr('s_9cf9d252a43d'))),
      if (state.failure != null)
        TextButton(
            onPressed: saving
                ? null
                : () => ref.read(journeyProvider.notifier).retry(),
            child: Text(tr('s_517ddb78f29d'))),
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
                      child: ExcludeSemantics(
                          child: FittedBox(
                              child: Text(['ሀ', 'ለ', 'መ', 'በ'][index % 4],
                                  style: const TextStyle(
                                      fontSize: 28,
                                      color: FidelColors.primary)))))),
              title: Text(tr('s_6d0b3c9c51f2', [index + 1]),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                      '${ageLabel(profile.ageBand)}${selected ? tr('s_e142cd0d1841') : ''}',
                      style: const TextStyle(
                          fontSize: 12, color: FidelColors.muted))),
              onTap: saving || token == null
                  ? null
                  : () => selectLearner(profile.id, token),
              trailing: unlocked
                  ? IconButton(
                      tooltip: tr('s_1ec6bfd1006f', [index + 1]),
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
                  child: Text(tr('s_7ec4e18f1ad3', [index + 1]))),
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
                          setState(() =>
                              error = saved ? null : tr('s_42e82f76ebac'));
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
                          child: Text(tr('s_461ad2c89e50', [index + 1]))))),
          ]),
        ));
  }
}
