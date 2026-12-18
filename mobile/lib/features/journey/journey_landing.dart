import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/fidel_brand.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_scene.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/grownups/grown_up_gate.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';
import '../../core/profiles/child_profile.dart';
import '../profiles/profile_screen.dart';
import '../games/learner_switch_notice.dart';
import '../games/learner_switch_providers.dart';
import '../../core/learning/evidence_providers.dart';
import 'companion_picker.dart';

class JourneyLanding extends ConsumerStatefulWidget {
  const JourneyLanding({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<JourneyLanding> createState() => _JourneyLandingState();
}

class _JourneyLandingState extends ConsumerState<JourneyLanding> {
  bool shellStarted = false;
  @override
  Widget build(BuildContext context) {
    final journey = ref.watch(journeyProvider);
    final snapshot = journey.snapshot;
    final active = snapshot?.activeProfile != null;
    if (active) shellStarted = true;
    return Stack(fit: StackFit.expand, children: [
      if (shellStarted) Offstage(offstage: !active, child: widget.child),
      if (snapshot == null)
        JourneyLoading(
            amharic: Localizations.localeOf(context).languageCode == 'am',
            failed: journey.failure != null,
            busy: journey.busy,
            onRetry: () => ref.read(journeyProvider.notifier).retry())
      else if (!active &&
          snapshot.profiles.isEmpty &&
          !snapshot.preferences.setupComplete)
        JourneySetupScreen(initialPreferences: snapshot.preferences)
      else if (!active)
        const LearnerChooser(),
    ]);
  }
}

class JourneyLoading extends StatelessWidget {
  const JourneyLoading(
      {super.key,
      required this.failed,
      required this.busy,
      required this.onRetry,
      this.amharic = false});
  final bool failed, busy;
  final bool amharic;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Scaffold(
      body: SafeArea(
          child: Center(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const MascotImage(mascot: FidelMascot.buna, size: 156),
                        const SizedBox(height: 18),
                        Text(
                            failed
                                ? FidelStrings(amharic)
                                    .message('loading.preserved')
                                : FidelStrings(amharic)
                                    .message('loading.opening'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 16),
                        if (failed) ...[
                          Semantics(
                              liveRegion: true,
                              child: Text(
                                  FidelStrings(amharic)
                                      .message('loading.failure'),
                                  textAlign: TextAlign.center)),
                          const SizedBox(height: 18),
                          FilledButton(
                              onPressed: busy ? null : onRetry,
                              child: Text(FidelStrings(amharic)
                                  .message('loading.retry'))),
                        ] else
                          const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator()),
                      ]))))));
}

class JourneySetupScreen extends ConsumerStatefulWidget {
  const JourneySetupScreen({super.key, required this.initialPreferences});
  final AppPreferences initialPreferences;
  @override
  ConsumerState<JourneySetupScreen> createState() => _JourneySetupScreenState();
}

class _JourneySetupScreenState extends ConsumerState<JourneySetupScreen> {
  int step = 0;
  bool unlocked = false;
  late bool amharic = widget.initialPreferences.language == AppLanguage.am;
  late bool sound = widget.initialPreferences.soundEnabled;
  late bool reduceMotion = widget.initialPreferences.reduceMotion;
  AgeBand? age;
  JourneyCompanion? companion;
  String? draftId;
  final scroll = ScrollController();
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(amharic).message(key, args);
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void moveTo(int next) {
    setState(() => step = next);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> save() async {
    if (age == null || companion == null) return;
    draftId ??= 'explorer-${DateTime.now().microsecondsSinceEpoch}';
    await ref.read(journeyProvider.notifier).setup(InitialJourneySetup(
        profile: ChildProfile(id: draftId!, ageBand: age!),
        language: amharic ? AppLanguage.am : AppLanguage.en,
        companion: companion!,
        soundEnabled: sound,
        reduceMotion: reduceMotion));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(journeyProvider);
    final titles = [
      tr('s_997495b47fab'),
      tr('s_b835b627c448'),
      tr('s_e258aa3c635c'),
      tr('s_9b755f4231e2')
    ];
    final enabled = !state.busy &&
        (step != 1 || unlocked) &&
        (step != 2 || age != null) &&
        (step != 3 || companion != null);
    return MediaQuery(
        data: MediaQuery.of(context).copyWith(
            disableAnimations:
                MediaQuery.disableAnimationsOf(context) || reduceMotion),
        child: Scaffold(
            body: SafeArea(child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 800;
          final contentWidth =
              box.maxWidth.clamp(0, 1080).toDouble() - (wide ? 72 : 40);
          return Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: ListView(
                      controller: scroll,
                      shrinkWrap: true,
                      padding: EdgeInsets.all(wide ? 36 : 20),
                      children: [
                        Row(children: [
                          const FidelBrand(),
                          const Spacer(),
                          Semantics(
                              label: tr('s_5f03880003e8', [step + 1]),
                              child: Row(
                                  children: List.generate(
                                      4,
                                      (index) => Container(
                                          width: index == step ? 24 : 9,
                                          height: 9,
                                          margin:
                                              const EdgeInsets.only(left: 5),
                                          decoration: BoxDecoration(
                                              color: index <= step
                                                  ? FidelColors.primary
                                                  : FidelColors.border,
                                              borderRadius:
                                                  BorderRadius.circular(8))))))
                        ]),
                        const SizedBox(height: 30),
                        if (wide)
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                    child: _stage(
                                        step == 3
                                            ? mascotFor(companion ??
                                                JourneyCompanion.buna)
                                            : FidelMascot.buna,
                                        wide: true)),
                                const SizedBox(width: 36),
                                Expanded(
                                    child: _body(context, titles[step], state)),
                              ])
                        else ...[
                          _stage(step == 3
                              ? mascotFor(companion ?? JourneyCompanion.buna)
                              : FidelMascot.buna),
                          const SizedBox(height: 24),
                          _body(context, titles[step], state),
                        ],
                        const SizedBox(height: 26),
                        Align(
                            alignment: Alignment.centerRight,
                            child: SizedBox(
                                width: wide ? (contentWidth - 36) / 2 : null,
                                child: Row(children: [
                                  if (step > 0)
                                    TextButton(
                                        onPressed: state.busy
                                            ? null
                                            : () => moveTo(step - 1),
                                        child: Text(tr('s_170e89560201'))),
                                  const Spacer(),
                                  Flexible(
                                      flex: 3,
                                      fit: FlexFit.tight,
                                      child: FilledButton.icon(
                                          onPressed: enabled
                                              ? (step == 3
                                                  ? save
                                                  : () => moveTo(step + 1))
                                              : null,
                                          icon: const FidelIcon(
                                              FidelIconType.arrow,
                                              color: Colors.white),
                                          label: Text(state.busy
                                              ? tr('s_e373420ba77f')
                                              : step == 3
                                                  ? tr('s_d065e8322862')
                                                  : tr('s_11bd1f7c90bf')))),
                                ]))),
                      ])));
        }))));
  }

  Widget _stage(FidelMascot friend, {bool wide = false}) => ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: SizedBox(
          height: wide
              ? 360
              : step == 0
                  ? 250
                  : 190,
          child: Stack(alignment: Alignment.center, children: [
            const Positioned.fill(child: FidelScene()),
            Positioned(
                top: 12,
                left: 18,
                child: Transform.rotate(
                    angle: -.16,
                    child: const FidelIcon(FidelIconType.spark,
                        size: 34, color: FidelColors.gold))),
            Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                    color: FidelColors.paper, shape: BoxShape.circle),
                child: ClipOval(
                    child: MascotImage(
                        mascot: friend,
                        size: wide
                            ? 280
                            : step == 0
                                ? 204
                                : 155,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter))),
            const Positioned(
                right: 20,
                bottom: 18,
                child: FidelIcon(FidelIconType.heart,
                    color: FidelColors.primary, size: 28)),
          ])));

  Widget _body(BuildContext context, String title, JourneyState state) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 18),
        if (step == 0) ...[
          Text(tr('s_95c941e17b9c')),
          const SizedBox(height: 20),
          Wrap(spacing: 12, runSpacing: 12, children: [
            _language(FidelStrings(amharic).message('language.english'), false),
            _language(FidelStrings(amharic).message('language.amharic'), true),
          ]),
        ] else if (step == 1) ...[
          if (!unlocked)
            GrownUpGate(
                amharic: amharic,
                onUnlocked: () => setState(() => unlocked = true))
          else ...[
            Text(tr('s_49423aacbc5b')),
            const SizedBox(height: 12),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: sound,
                onChanged: (value) => setState(() => sound = value),
                title: Text(tr('s_fa4ab421984b')),
                subtitle: Text(tr('s_603b1e8ee9f5'))),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: reduceMotion,
                onChanged: (value) => setState(() => reduceMotion = value),
                title: Text(tr('s_79c3ebdaba5d')),
                subtitle: Text(tr('s_004dd4982bca'))),
          ],
        ] else if (step == 2) ...[
          Text(tr('s_02d5f22647be')),
          const SizedBox(height: 16),
          for (final band in AgeBand.values)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ageChoice(band)),
        ] else ...[
          Text(tr('s_10a8e3c02c68')),
          const SizedBox(height: 20),
          CompanionPicker(
              selected: companion,
              amharic: amharic,
              enabled: !state.busy,
              onSelected: (value) => setState(() => companion = value)),
        ],
        if (state.failure != null)
          Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                        liveRegion: true,
                        child: Text(tr('s_58b5d317adfb'),
                            style: const TextStyle(
                                color: FidelColors.primary,
                                fontWeight: FontWeight.w700))),
                    TextButton(
                        onPressed: state.busy
                            ? null
                            : () => ref
                                .read(journeyProvider.notifier)
                                .retry(reopen: true),
                        child: Text(tr('s_517ddb78f29d'))),
                  ])),
      ]);

  Widget _language(String label, bool value) => Semantics(
      selected: amharic == value,
      child: OutlinedButton(
          onPressed: () => setState(() => amharic = value),
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(130, 58),
              backgroundColor:
                  amharic == value ? FidelColors.lavender : FidelColors.paper,
              side: BorderSide(
                  color: amharic == value
                      ? FidelColors.primary
                      : FidelColors.border,
                  width: 2)),
          child: Text(label, style: const TextStyle(fontSize: 19))));

  Widget _ageChoice(AgeBand band) {
    final index = band.index;
    return Semantics(
        selected: age == band,
        child: Material(
            color: [
              FidelColors.mint,
              FidelColors.peach,
              FidelColors.lavender
            ][index],
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(
                    color:
                        age == band ? FidelColors.primary : Colors.transparent,
                    width: 2)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: () => setState(() => age = band),
                child: Padding(
                    padding: const EdgeInsets.all(17),
                    child: Row(children: [
                      FidelIcon(
                          [
                            FidelIconType.leaf,
                            FidelIconType.play,
                            FidelIconType.read
                          ][index],
                          size: 32,
                          color: FidelColors.primary),
                      const SizedBox(width: 15),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(
                                [
                                  tr('s_309bcc4f0a95'),
                                  tr('s_91073a12e280'),
                                  tr('s_80510adb4a8c')
                                ][index],
                                style: const TextStyle(
                                    fontSize: 19, fontWeight: FontWeight.w800)),
                            Text([
                              tr('s_b2f4d503a677'),
                              tr('s_83315743ebe9'),
                              tr('s_50bcc596770a'),
                            ][index]),
                          ])),
                      if (age == band)
                        const FidelIcon(FidelIconType.check,
                            color: FidelColors.primary),
                    ])))));
  }
}

class LearnerChooser extends ConsumerStatefulWidget {
  const LearnerChooser({super.key});
  @override
  ConsumerState<LearnerChooser> createState() => _LearnerChooserState();
}

class _LearnerChooserState extends ConsumerState<LearnerChooser> {
  FamilySwitchRequesterLease? requester;
  final switchNoticeKey = GlobalKey();
  final scroll = ScrollController();
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    requester ??= ref
        .read(familySwitchRequesterRegistryProvider)
        .register(context, FamilySwitchRequesterRole.chooser);
  }

  @override
  void dispose() {
    requester?.close();
    scroll.dispose();
    super.dispose();
  }

  Future<void> selectLearner(String id, Object token) async {
    final registry = ref.read(familySwitchRequesterRegistryProvider);
    if (!registry.isCurrent(token)) return;
    final coordinator = ref.read(learnerSwitchCoordinatorProvider);
    await coordinator.request(id, requester: token);
    final request = coordinator.state.request;
    if (!mounted ||
        request == null ||
        !coordinator.isRequestFor(request, token) ||
        !registry.isCurrent(token)) {
      return;
    }
    // Build the top notice if a late learner tile was outside its lazy region.
    if (scroll.hasClients) scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !registry.isCurrent(token) ||
          !identical(coordinator.state.request, request)) {
        return;
      }
      final notice = switchNoticeKey.currentContext;
      if (notice != null) Scrollable.ensureVisible(notice, alignment: 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(journeyProvider);
    ref.watch(familySwitchRequesterRegistryProvider);
    final switching = ref.watch(learnerSwitchStateProvider).request != null;
    final blocked =
        state.busy || ref.watch(learningStorageBusyProvider) || switching;
    final token = requester?.token;
    final snapshot = state.snapshot!;
    final am = snapshot.preferences.language == AppLanguage.am;
    String tr(String key, [List<Object?> args = const []]) =>
        FidelStrings(am).message(key, args);
    return Scaffold(
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ListView(
                        controller: scroll,
                        padding: const EdgeInsets.all(24),
                        children: [
                          const Align(
                              alignment: Alignment.centerLeft,
                              child: FidelBrand()),
                          const SizedBox(height: 24),
                          const Center(
                              child: MascotImage(
                                  mascot: FidelMascot.buna, size: 150)),
                          Text(tr('s_55c0689d52fc'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineLarge),
                          const SizedBox(height: 12),
                          Text(tr('s_bf594c2a0219'),
                              textAlign: TextAlign.center),
                          const SizedBox(height: 24),
                          LearnerSwitchNotice(
                              key: switchNoticeKey,
                              requester: token,
                              amharic: am),
                          for (var index = 0;
                              index < snapshot.profiles.length;
                              index++)
                            Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Material(
                                    color: [
                                      FidelColors.mint,
                                      FidelColors.peach,
                                      FidelColors.lavender
                                    ][index % 3],
                                    borderRadius: BorderRadius.circular(24),
                                    clipBehavior: Clip.antiAlias,
                                    child: ListTile(
                                        contentPadding:
                                            const EdgeInsets.all(14),
                                        leading: ClipOval(
                                            child: MascotImage(
                                                size: 62,
                                                mascot: mascotFor(snapshot
                                                    .learnerPreferences[snapshot
                                                        .profiles[index].id]!
                                                    .companion),
                                                fit: BoxFit.cover,
                                                alignment:
                                                    Alignment.topCenter)),
                                        title: Text(
                                            tr('s_6d0b3c9c51f2', [index + 1]),
                                            style: const TextStyle(
                                                fontSize: 21,
                                                fontWeight: FontWeight.w800)),
                                        trailing: const FidelIcon(
                                            FidelIconType.arrow,
                                            color: FidelColors.primary),
                                        onTap: blocked || token == null
                                            ? null
                                            : () {
                                                if (!ref
                                                    .read(
                                                        familySwitchRequesterRegistryProvider)
                                                    .isCurrent(token)) {
                                                  return;
                                                }
                                                selectLearner(
                                                    snapshot.profiles[index].id,
                                                    token);
                                              }))),
                          if (state.failure != null)
                            Semantics(
                                liveRegion: true,
                                child: Text(tr('s_95b91e9c14a6'))),
                          if (state.busy) const LinearProgressIndicator(),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                              onPressed: blocked
                                  ? null
                                  : () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const ProfileScreen())),
                              icon: const FidelIcon(FidelIconType.lock),
                              label: Text(tr('s_7cb26c4f0313'))),
                        ])))));
  }
}
