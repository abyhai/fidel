import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/celebration_frame.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/games/life_play.dart';
import '../../core/games/life_play_rewards.dart';
import '../../core/grownups/grown_up_gate.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/localization/fidel_language_scope.dart';
import '../../core/localization/fidel_strings.dart';
import '../../core/profiles/child_profile.dart';
import '../../core/storage/profile_providers.dart';
import 'life_food_art.dart';
import 'life_kindness_art.dart';
import 'kitchen_recipe_gallery.dart';

/// Saves participation flags, never assessed answers or mastery.
class LifePlayScreen extends ConsumerStatefulWidget {
  const LifePlayScreen(
      {super.key,
      required this.profile,
      required this.amharic,
      this.initialWorld = LifeWorld.kitchen});
  final ChildProfile profile;
  final bool amharic;
  final LifeWorld initialWorld;

  @override
  ConsumerState<LifePlayScreen> createState() => _LifePlayScreenState();
}

class _LifePlayScreenState extends ConsumerState<LifePlayScreen> {
  late final LifePlaySession play = LifePlaySession(widget.profile.ageBand);
  // A new mission, prompt or completion uses a new ListView key. Do not
  // restore a previous prompt's scroll position from its route.
  final _scroll = ScrollController(keepScrollOffset: false);
  late LifeWorld selectedWorld = widget.initialWorld;
  bool retired = false;
  bool loading = true;
  bool saving = false;
  bool loadFailed = false;
  bool saveFailed = false;
  bool acknowledged = false;
  LifePlayRewardSnapshot? saved;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<LifePlayRewardRepository> _repository() async {
    final repository = await ref.read(profileRepositoryProvider.future);
    if (repository is! LifePlayRewardRepository) {
      throw StateError('Life play reward storage unavailable');
    }
    return repository as LifePlayRewardRepository;
  }

  Future<void> _load({bool retry = false}) async {
    if (!mounted || retired) return;
    if (retry && !ref.read(learningStorageReopenerProvider)()) return;
    setState(() {
      loading = true;
      loadFailed = false;
    });
    try {
      final repository = await _repository();
      final snapshot = await repository.loadLifePlayRewards(widget.profile.id);
      if (!mounted || retired) return;
      if (snapshot.binding.learnerId != widget.profile.id ||
          snapshot.binding.ageBand != widget.profile.ageBand) {
        setState(() => retired = true);
        return;
      }
      setState(() {
        saved = snapshot;
        play.acceptSavedCompletions(snapshot.rewards.completed);
        loading = false;
      });
    } catch (_) {
      if (mounted && !retired) {
        setState(() {
          loading = false;
          loadFailed = true;
        });
      }
    }
  }

  Future<void> _choose(
      LifeMissionId missionId, int index, LifeItem item) async {
    if (!mounted || !current || saving) return;
    var accepted = false;
    setState(() => accepted = play.choose(missionId, index, item));
    if (accepted && play.finished && !acknowledged) await _save();
  }

  Future<void> _save() async {
    if (!mounted || !current || saving || !play.finished || acknowledged) {
      return;
    }
    final binding = saved!.binding;
    final missionId = play.mission!.id;
    final mutations = ref.read(evidenceMutationCountProvider.notifier);
    final revision = ref.read(matchingSummaryRevisionProvider.notifier);
    setState(() {
      saving = true;
      saveFailed = false;
    });
    mutations.state++;
    try {
      final repository = await _repository();
      if (!mounted || retired) return;
      final result =
          await repository.completeLifePlayMission(binding, missionId);
      if (result.binding != binding ||
          !result.rewards.completed.contains(missionId)) {
        throw StateError('Life play completion acknowledgement differs');
      }
      if (revision.mounted) revision.state++;
      if (!mounted || retired) return;
      setState(() {
        saved = result;
        play.acceptSavedCompletions(result.rewards.completed);
        acknowledged = true;
      });
    } catch (_) {
      if (mounted && !retired) setState(() => saveFailed = true);
    } finally {
      if (mutations.mounted) mutations.state--;
      if (mounted) setState(() => saving = false);
    }
  }

  bool get amharic =>
      FidelLanguageScope.amharicOf(context, fallback: widget.amharic);
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(amharic).message(key, args);
  String itemName(LifeItem item) => tr('life.item.${item.name}');
  String otherName(LifeItem item) =>
      FidelStrings(!amharic).message('life.item.${item.name}');

  bool get current {
    final profile = ref.read(journeyProvider).snapshot?.activeProfile;
    return !retired &&
        saved != null &&
        !loading &&
        profile?.id == widget.profile.id &&
        profile?.ageBand == widget.profile.ageBand &&
        !ref.read(learningStorageBusyProvider);
  }

  void act(VoidCallback action) {
    if (mounted && current) setState(action);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(activeChildProvider, (_, id) {
      if (id != widget.profile.id) setState(() => retired = true);
    });
    ref.listen(
        journeyProvider.select((s) => s.snapshot?.activeProfile?.ageBand),
        (_, age) {
      if (age != null && age != widget.profile.ageBand) {
        setState(() => retired = true);
      }
    });
    ref.listen(restoredJourneyRevisionProvider, (_, __) {
      setState(() => retired = true);
    });
    final profile = ref.watch(journeyProvider).snapshot?.activeProfile;
    final busy = ref.watch(learningStorageBusyProvider);
    final savedStars = saved?.fidelStars ?? 0;
    final unavailable = retired ||
        profile?.id != widget.profile.id ||
        profile?.ageBand != widget.profile.ageBand;
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(title: Text(tr('life.title'))),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints:
                  BoxConstraints(maxWidth: play.mission == null ? 1080 : 760),
              child: unavailable
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(tr('life.learner_changed')),
                    )
                  : ListView(
                      controller: _scroll,
                      primary: false,
                      key: ValueKey(
                          (play.mission?.id, play.stepIndex, play.finished)),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      children: [
                        if (saved != null) ...[
                          _rewards(savedStars),
                          const SizedBox(height: 8),
                        ],
                        if (loading || busy) Text(tr('life.wait_storage')),
                        if (loadFailed) ...[
                          Text(tr('life.stars_unavailable')),
                          FilledButton(
                            onPressed: busy ? null : () => _load(retry: true),
                            child: Text(tr('life.retry_storage')),
                          ),
                        ] else if (!loading && saved != null) ...[
                          if (play.mission == null)
                            ..._map(savedStars, busy)
                          else
                            ..._mission(play.mission!, busy),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rewards(int savedStars) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: Row(
              children: [
                const ExcludeSemantics(
                    child: Icon(Icons.star_rounded,
                        size: 20, color: FidelColors.primary)),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(tr('life.play_stars', [play.stars]),
                        style: const TextStyle(fontSize: 12))),
              ],
            )),
            const SizedBox(width: 16),
            Expanded(
                child: Text(tr('life.saved_stars', [savedStars]),
                    style: const TextStyle(fontSize: 12))),
          ],
        ),
      );

  List<Widget> _map(int savedStars, bool busy) => [
        LayoutBuilder(builder: (context, box) {
          final columns = MediaQuery.textScalerOf(context).scale(16) > 21 ||
                  box.maxWidth < 300
              ? 1
              : box.maxWidth >= 760
                  ? 4
                  : 2;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final world in LifeWorld.values)
                SizedBox(
                    width: (box.maxWidth - 8 * (columns - 1)) / columns,
                    child: Semantics(
                        label: tr('life.shortcut.${world.name}'),
                        checked: selectedWorld == world,
                        enabled: !busy,
                        button: true,
                        inMutuallyExclusiveGroup: true,
                        excludeSemantics: true,
                        onTap: busy
                            ? null
                            : () => act(() => selectedWorld = world),
                        child: ChoiceChip(
                          key: ValueKey('life-world-${world.name}'),
                          avatar: ExcludeSemantics(
                              child: ClipOval(
                                  child: MascotImage(
                                      mascot: _friend(world),
                                      size: 36,
                                      fit: BoxFit.cover))),
                          avatarBoxConstraints: const BoxConstraints.tightFor(
                              width: 36, height: 36),
                          label: Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(
                                child: Text(tr('life.shortcut.${world.name}'),
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800))),
                            if (selectedWorld == world) ...[
                              const SizedBox(width: 6),
                              const ExcludeSemantics(
                                  child: Icon(Icons.check_circle_rounded,
                                      size: 18, color: FidelColors.primary)),
                            ],
                          ]),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          labelPadding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 10),
                          selectedColor: _worldColor(world),
                          showCheckmark: false,
                          side: BorderSide(
                              color: selectedWorld == world
                                  ? FidelColors.primary
                                  : FidelColors.border,
                              width: selectedWorld == world ? 2 : 1),
                          selected: selectedWorld == world,
                          onSelected: busy
                              ? null
                              : (_) => act(() => selectedWorld = world),
                        ))),
            ],
          );
        }),
        const SizedBox(height: 16),
        if (selectedWorld == LifeWorld.kitchen) ...[
          KitchenWelcome(amharic: amharic, completed: play.completed),
          KitchenRecipeGallery(
              amharic: amharic,
              completed: play.completed,
              isUnlocked: (mission) => play.unlocked(mission, savedStars),
              onOpen:
                  busy ? null : (mission) => _openMission(mission, savedStars)),
        ] else if (selectedWorld == LifeWorld.kindness) ...[
          Text(tr('life.world.${selectedWorld.name}'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          _gardenProgress(),
          for (var level = 1; level <= 3; level++) ...[
            const SizedBox(height: 20),
            Text(tr('life.garden.level$level'),
                style: Theme.of(context).textTheme.titleLarge),
            for (final mission in lifeMissions.where(
                (m) => m.world == LifeWorld.kindness && m.level == level))
              _missionTile(mission, savedStars, busy),
          ],
        ] else ...[
          Text(tr('life.world.${selectedWorld.name}'),
              style: Theme.of(context).textTheme.titleLarge),
          if (selectedWorld == LifeWorld.technology)
            _techProgress()
          else
            _languageProgress(),
          for (var level = 1; level <= 3; level++) ...[
            const SizedBox(height: 12),
            Text(tr('life.level', [level]),
                style: Theme.of(context).textTheme.titleLarge),
            for (final mission in lifeMissions
                .where((m) => m.world == selectedWorld && m.level == level))
              _missionTile(mission, savedStars, busy),
          ],
        ],
        const SizedBox(height: 12),
        Text(tr('life.reward_rule')),
      ];

  void _openMission(LifeMission mission, int savedStars) {
    if (!current ||
        play.mission != null ||
        !play.unlocked(mission, savedStars)) {
      return;
    }
    act(() {
      if (play.begin(mission, savedStars)) {
        acknowledged = false;
        saveFailed = false;
      }
    });
  }

  Widget _gardenProgress() {
    final count = play.gardenFlowers;
    final badge = count >= 9
        ? 'life.garden.full'
        : count >= 6
            ? 'life.garden.grove'
            : count >= 3
                ? 'life.garden.bloom'
                : 'life.garden.seedling';
    return Card(
      color: FidelColors.mint,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(badge)),
            const SizedBox(height: 8),
            Text(tr('life.garden.flowers', [count, 9]),
                key: const ValueKey('life-garden-progress')),
            const SizedBox(height: 8),
            LifeGardenFlowers(count: count),
          ],
        ),
      ),
    );
  }

  Widget _techProgress() {
    final count = play.technologyProjects;
    final tier = count >= 9
        ? 3
        : count >= 6
            ? 2
            : count >= 3
                ? 1
                : 0;
    return Card(
      color: FidelColors.sky,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('life.tech.badge$tier'),
              style: Theme.of(context).textTheme.titleLarge),
          Text(tr('life.tech.projects', [count, 9])),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: count / 9),
        ]),
      ),
    );
  }

  Widget _languageProgress() {
    final count = play.languageCollections;
    final tier = count >= 6
        ? 3
        : count >= 4
            ? 2
            : count >= 2
                ? 1
                : 0;
    return Card(
      color: FidelColors.lavender,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('life.words.badge$tier'),
                style: Theme.of(context).textTheme.titleLarge),
            Text(tr('life.words.collections', [count, 6]),
                key: const ValueKey('life-words-progress')),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final mission in languageMissions)
                  Semantics(
                    label:
                        '${tr(mission.titleKey)} — ${tr(play.completed.contains(mission.id) ? 'life.star_earned' : 'life.words.not_collected')}',
                    child: ExcludeSemantics(
                      child: CircleAvatar(
                        key: ValueKey('life-word-sticker-${mission.id.name}'),
                        backgroundColor: play.completed.contains(mission.id)
                            ? FidelColors.sunbeam
                            : Colors.white,
                        child: Icon(
                          _languageIcon(mission.language!),
                          color: play.completed.contains(mission.id)
                              ? FidelColors.primary
                              : FidelColors.muted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _missionTile(LifeMission mission, int savedStars, bool busy) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Card(
          color: _worldColor(mission.world),
          child: ListTile(
            key: ValueKey('life-mission-${mission.id.name}'),
            leading: mission.technology != null
                ? Icon(_techIcon(mission.technology!), size: 32)
                : mission.garden != null
                    ? Icon(kindnessThemeIcon(mission.garden!), size: 32)
                    : mission.language != null
                        ? Icon(_languageIcon(mission.language!), size: 32)
                        : mission.meal == null
                            ? Icon(_worldIcon(mission.world), size: 32)
                            : _itemArt(mission.steps.first.correct, 42),
            title: Text(tr(mission.titleKey)),
            subtitle: Text(play.completed.contains(mission.id)
                ? tr('life.star_earned')
                : play.unlocked(mission, savedStars)
                    ? tr('life.level', [mission.level])
                    : tr('life.locked', [mission.requiredStars])),
            trailing: Icon(play.completed.contains(mission.id)
                ? Icons.star_rounded
                : play.unlocked(mission, savedStars)
                    ? Icons.play_arrow_rounded
                    : Icons.lock_outline),
            enabled: !busy && play.unlocked(mission, savedStars),
            onTap: busy || !play.unlocked(mission, savedStars)
                ? null
                : () => act(() {
                      if (play.begin(mission, savedStars)) {
                        acknowledged = false;
                        saveFailed = false;
                      }
                    }),
          ),
        ),
      );

  Future<void> _showRecipe(LifeMission mission) async {
    if (!current || !acknowledged || mission.meal == null) return;
    var unlocked = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(tr('life.kitchen.parent_title')),
          scrollable: true,
          content: unlocked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr(mission.titleKey),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Text(tr(mission.parentRecipeKey),
                        key: const ValueKey('life-parent-recipe-detail')),
                    const SizedBox(height: 12),
                    Text(tr('life.parent_note')),
                  ],
                )
              : GrownUpGate(
                  amharic: amharic,
                  onUnlocked: () {
                    if (mounted && current && acknowledged) {
                      update(() => unlocked = true);
                    }
                  },
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(tr('close')),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _mission(LifeMission mission, bool busy) {
    final index = play.stepIndex;
    final step = play.step!;
    final correct = play.feedback == LifeFeedback.correct;
    final counting = step.prompt == 'life.kitchen.count';
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const ValueKey('life-map'),
          onPressed: busy || (play.finished && !acknowledged)
              ? null
              : () => act(play.backToMap),
          icon: const Icon(Icons.arrow_back),
          label: Text(tr('life.map')),
        ),
      ),
      Text(tr(mission.titleKey),
          style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 12),
      if (play.finished && !acknowledged) ...[
        Semantics(
          liveRegion: true,
          child: Text(tr(saveFailed ? 'life.save_failed' : 'life.saving_star')),
        ),
        if (saveFailed)
          FilledButton(
            onPressed: busy ? null : _save,
            child: Text(tr('life.retry_storage')),
          ),
      ] else if (play.finished)
        CelebrationFrame(
          key: ValueKey(mission.id),
          child: Card(
            color: _worldColor(mission.world),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                      child: MascotImage(
                          mascot: _friend(mission.world), size: 100)),
                  Text(tr('life.completed'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge),
                  if (mission.world == LifeWorld.kitchen) _ingredients(mission),
                  if (mission.id == LifeMissionId.robot)
                    Center(child: _robotBoard(3)),
                  if (play.program != null) _programBoard(play.program!),
                  if (mission.technology == TechnologyTheme.assembly)
                    _computer(mission),
                  if (mission.language != null) _wordCollection(),
                  if (mission.world != LifeWorld.kitchen &&
                      mission.language == null &&
                      mission.id != LifeMissionId.robot &&
                      play.program == null &&
                      mission.technology != TechnologyTheme.assembly)
                    Icon(_worldIcon(mission.world), size: 64),
                  if (mission.garden != null) ...[
                    Center(
                        child: KindnessSceneArt(
                            theme: mission.garden!,
                            feedback: LifeFeedback.correct)),
                    if (play.lastChoice != null)
                      _consequence(step, play.lastChoice!),
                  ],
                  Text(tr(mission.resultKey), textAlign: TextAlign.center),
                  if (mission.world == LifeWorld.kitchen) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const ValueKey('life-parent-recipe'),
                      onPressed: busy ? null : () => _showRecipe(mission),
                      icon: const Icon(Icons.menu_book),
                      label: Text(tr('life.kitchen.parent_button')),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: busy ? null : () => act(play.backToMap),
                    child: Text(tr('life.map')),
                  ),
                ],
              ),
            ),
          ),
        )
      else if (play.program != null)
        ..._programControls(mission, busy)
      else ...[
        Text(tr('life.step_count', [index + 1, play.steps.length])),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: index / play.steps.length),
        const SizedBox(height: 12),
        Card(
          color: _worldColor(mission.world),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                MascotImage(mascot: _friend(mission.world), size: 52),
                if (mission.language != null)
                  _languagePrompt(mission, step)
                else
                  Text(
                      counting
                          ? tr(step.prompt,
                              [mission.quantity!.first, mission.quantity!.more])
                          : tr(step.prompt),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge),
                if (step.scene != null)
                  KindnessSceneArt(
                    theme: step.scene!,
                    feedback: play.feedback,
                    feeling: step.scene == KindnessTheme.feelings
                        ? step.correct
                        : null,
                  ),
                if (mission.world == LifeWorld.kitchen) _ingredients(mission),
                if (counting) _countPieces(mission.quantity!),
                if (mission.technology == TechnologyTheme.assembly)
                  _computer(mission),
                if (mission.technology == TechnologyTheme.patterns)
                  _pattern(step),
                if (mission.id == LifeMissionId.robot)
                  _robotBoard(index + (correct ? 1 : 0)),
                if (mission.language == null &&
                    (play.hinted ||
                        widget.profile.ageBand == AgeBand.toddler)) ...[
                  if (step.scene != null) Text(tr('life.garden.model')),
                  _picture(step.correct),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (mission.language != null)
          _languageChoices(mission, index, busy || correct)
        else
          for (final item in play.choices)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                key: ValueKey('life-choice-${item.name}'),
                onPressed: busy || correct
                    ? null
                    : () => _choose(mission.id, index, item),
                child: Row(
                  children: [
                    _itemArt(item, 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(itemName(item)),
                          Text(otherName(item),
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        Semantics(
          liveRegion: true,
          child: Text(tr(switch (play.feedback) {
            LifeFeedback.ready => 'life.pick',
            LifeFeedback.retry => 'life.retry',
            LifeFeedback.correct => 'life.correct',
          })),
        ),
        if (step.scene != null && play.lastChoice != null)
          _consequence(step, play.lastChoice!),
        if (correct)
          FilledButton(
            key: const ValueKey('life-next'),
            onPressed: busy ? null : () => act(play.next),
            child: Text(tr('life.next')),
          )
        else if (widget.profile.ageBand != AgeBand.toddler && !play.hinted)
          TextButton(
            onPressed: busy
                ? null
                : () {
                    act(() => play.hinted = true);
                    if (mission.language != null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
                      });
                    }
                  },
            child: Text(tr('life.hint')),
          ),
      ],
    ];
  }

  String _amharicWord(LifeItem item) =>
      FidelStrings(true).message('life.item.${item.name}');

  String _englishWord(LifeItem item) =>
      FidelStrings(false).message('life.item.${item.name}');

  Widget _languagePrompt(LifeMission mission, LifeStep step) {
    final age = widget.profile.ageBand;
    final model = age == AgeBand.toddler ||
        play.hinted ||
        play.feedback == LifeFeedback.correct;
    final sentence = age == AgeBand.earlyReader &&
        mission.language == LanguageTheme.sentences;
    return Column(
      key: const ValueKey('life-word-prompt'),
      children: [
        Text(
          tr(sentence
              ? 'life.words.fill'
              : switch (age) {
                  AgeBand.toddler => 'life.words.match',
                  AgeBand.preschool => 'life.words.find_picture',
                  AgeBand.earlyReader => 'life.words.picture',
                }),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (sentence) ...[
          Text(FidelStrings(true).message(step.prompt),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          if (!amharic)
            Text(FidelStrings(false).message(step.prompt),
                textAlign: TextAlign.center),
        ] else if (age == AgeBand.preschool)
          Text(_amharicWord(step.correct),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium)
        else if (!model)
          Semantics(
            label: _englishWord(step.correct),
            child: ExcludeSemantics(child: _wordArt(step.correct, 84)),
          ),
        if (model) _picture(step.correct),
      ],
    );
  }

  Widget _languageChoices(LifeMission mission, int index, bool disabled) {
    final age = widget.profile.ageBand;
    final wordsOnly = age == AgeBand.earlyReader;
    return LayoutBuilder(builder: (context, box) {
      final twoColumns = box.maxWidth >= 260 &&
          MediaQuery.textScalerOf(context).scale(16) <= 21;
      final width = twoColumns ? (box.maxWidth - 8) / 2 : box.maxWidth;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in play.choices)
            SizedBox(
              width: width,
              child: OutlinedButton(
                key: ValueKey('life-choice-${item.name}'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 76),
                    padding: const EdgeInsets.all(10)),
                onPressed:
                    disabled ? null : () => _choose(mission.id, index, item),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!wordsOnly)
                      Semantics(
                        label: _englishWord(item),
                        child: ExcludeSemantics(child: _wordArt(item, 48)),
                      ),
                    if (age != AgeBand.preschool)
                      Text(_amharicWord(item),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge),
                    if (age == AgeBand.toddler)
                      Text(_englishWord(item), textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _wordCollection() => Column(
        key: const ValueKey('life-word-collection'),
        children: [
          Text(tr('life.words.review'),
              style: Theme.of(context).textTheme.titleLarge),
          for (final step in play.steps)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                _wordArt(step.correct, 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_amharicWord(step.correct),
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(_englishWord(step.correct)),
                    ],
                  ),
                ),
              ]),
            ),
        ],
      );

  Widget _computer(LifeMission mission) {
    final count = play.finished
        ? play.steps.length
        : play.stepIndex + (play.feedback == LifeFeedback.correct ? 1 : 0);
    final parts = play.steps.map((step) => step.correct).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < parts.length; i++)
              Semantics(
                label:
                    '${itemName(parts[i])} — ${tr(i < count ? 'life.tech.placed' : 'life.tech.empty')}',
                child: Container(
                  key: ValueKey('life-part-${parts[i].name}'),
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: i < count ? FidelColors.mint : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color:
                            i < count ? FidelColors.forest : FidelColors.border,
                        width: 2),
                  ),
                  child: Center(
                      child: Icon(_itemIcon(parts[i]),
                          size: 36,
                          color: i < count
                              ? FidelColors.forest
                              : FidelColors.muted)),
                ),
              ),
          ]),
    );
  }

  Widget _pattern(LifeStep step) {
    final a = step.options[1];
    final b = step.options[2];
    final c = step.correct;
    final items =
        widget.profile.ageBand == AgeBand.earlyReader && play.stepIndex >= 2
            ? [a, b, c, a, b]
            : [c, a, c, a];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final item in items)
              Semantics(label: itemName(item), child: _itemArt(item, 36)),
            if (play.feedback == LifeFeedback.correct)
              _itemArt(c, 36)
            else
              const Icon(Icons.help_outline, size: 36),
          ]),
    );
  }

  Widget _programBoard(TechRouteSession route) {
    final plan = route.plan;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: Column(children: [
          for (var row = 0; row < plan.size; row++)
            Row(children: [
              for (var col = 0; col < plan.size; col++)
                Expanded(child: _robotCell(route, row, col)),
            ]),
        ]),
      ),
    );
  }

  Widget _robotCell(TechRouteSession route, int row, int col) {
    final index = row * route.plan.size + col;
    final robot = route.position == index;
    final goal = route.plan.goal == index;
    final blocked = route.plan.blocked.contains(index);
    final key = robot && goal
        ? 'life.tech.arrived'
        : robot
            ? 'life.tech.robot'
            : goal
                ? 'life.tech.goal'
                : blocked
                    ? 'life.tech.wall'
                    : 'life.tech.empty';
    return Semantics(
      label: tr('life.tech.cell', [row + 1, col + 1, tr(key)]),
      child: Container(
        height: 46,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: goal
              ? FidelColors.sunbeam
              : blocked
                  ? FidelColors.pink
                  : Colors.white,
          border: Border.all(color: FidelColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
            robot
                ? Icons.smart_toy_rounded
                : goal
                    ? Icons.star_rounded
                    : blocked
                        ? Icons.block
                        : Icons.circle_outlined,
            color: FidelColors.forest),
      ),
    );
  }

  List<Widget> _programControls(LifeMission mission, bool busy) {
    final route = play.program!;
    return [
      Card(
        color: FidelColors.sky,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(children: [
            Text(
                tr(route.plan.debug
                    ? 'life.tech.debug_instruction'
                    : 'life.tech.route_instruction'),
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            _programBoard(route),
            const SizedBox(height: 6),
            Text(tr('life.tech.program_count',
                [route.commands.length, route.plan.solution.length])),
            Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (i, command) in route.commands.indexed)
                    Semantics(
                        label:
                            tr('life.tech.command', [i + 1, itemName(command)]),
                        child: Chip(
                            avatar: Icon(_itemIcon(command)),
                            label: Text('${i + 1}'))),
                ]),
            if (widget.profile.ageBand == AgeBand.toddler)
              Wrap(alignment: WrapAlignment.center, children: [
                Text(tr('life.tech.model')),
                for (final command in route.plan.solution)
                  Semantics(
                      label: itemName(command),
                      child: Icon(_itemIcon(command), size: 24)),
              ]),
            Semantics(
                liveRegion: true,
                child: Text(tr('life.tech.route.${route.result.name}'),
                    key: const ValueKey('life-route-feedback'),
                    textAlign: TextAlign.center)),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final command in route.plan.commands)
              OutlinedButton(
                key: ValueKey('life-command-${command.name}'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(56, 52),
                    padding: const EdgeInsets.all(8)),
                onPressed: busy || route.full
                    ? null
                    : () => act(() => route.add(command)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_itemIcon(command), size: 26),
                  Text(itemName(command)),
                ]),
              ),
          ]),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        TextButton.icon(
            key: const ValueKey('life-program-undo'),
            onPressed:
                busy || route.commands.isEmpty ? null : () => act(route.undo),
            icon: const Icon(Icons.undo),
            label: Text(tr('life.tech.undo'))),
        TextButton.icon(
            key: const ValueKey('life-program-clear'),
            onPressed:
                busy || route.commands.isEmpty ? null : () => act(route.clear),
            icon: const Icon(Icons.refresh),
            label: Text(tr('life.tech.clear'))),
      ]),
      FilledButton.icon(
        key: const ValueKey('life-program-run'),
        onPressed: busy || !route.full
            ? null
            : () async {
                if (!current ||
                    saving ||
                    play.finished ||
                    !identical(play.program, route)) {
                  return;
                }
                var success = false;
                setState(() => success = play.runProgram(mission.id));
                if (success) await _save();
              },
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(tr('life.tech.run')),
      ),
    ];
  }

  Widget _consequence(LifeStep step, LifeItem choice) => Semantics(
        liveRegion: true,
        child: Card(
          key: const ValueKey('life-kindness-consequence'),
          color: FidelColors.mint,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(tr(step.consequenceKey(choice)),
                textAlign: TextAlign.center),
          ),
        ),
      );

  Widget _picture(LifeItem item) => Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            if (play.mission?.language != null)
              _wordArt(item, 64)
            else
              _itemArt(item, 64),
            Text(itemName(item)),
            Text(otherName(item)),
          ],
        ),
      );

  Widget _ingredients(LifeMission mission) {
    final accepted = play.finished
        ? play.steps.length
        : play.stepIndex + (play.feedback == LifeFeedback.correct ? 1 : 0);
    final ingredients = play.steps
        .take(accepted)
        .where(mission.steps.contains)
        .map((step) => step.correct)
        .toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          LifeKitchenPlate(ingredients),
          const SizedBox(height: 8),
          Text(tr('life.bowl', [ingredients.length, mission.steps.length])),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final item in ingredients)
                Chip(
                  avatar: _itemArt(item, 24),
                  label: Text(itemName(item)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _countPieces(KitchenQuantity quantity) => Semantics(
        label: tr('life.kitchen.count_pieces', [
          quantity.first,
          quantity.more,
          itemName(quantity.item),
        ]),
        child: ExcludeSemantics(
          child: Column(children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < quantity.first; i++)
                  _itemArt(quantity.item, 44),
              ],
            ),
            const Icon(Icons.add, color: FidelColors.primary),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < quantity.more; i++)
                  _itemArt(quantity.item, 44),
              ],
            ),
          ]),
        ),
      );

  Widget _robotBoard(int index) {
    final robot = [6, 3, 4, 5][index];
    return ExcludeSemantics(
      child: SizedBox(
        width: 156,
        child: Column(
          children: [
            for (var row = 0; row < 3; row++)
              Row(
                children: [
                  for (var col = 0; col < 3; col++)
                    Expanded(
                      child: Container(
                        height: 46,
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          row * 3 + col == robot
                              ? Icons.smart_toy
                              : row * 3 + col == 5
                                  ? Icons.local_florist
                                  : Icons.circle_outlined,
                          color: FidelColors.forest,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

Color _worldColor(LifeWorld world) => switch (world) {
      LifeWorld.kitchen => FidelColors.peach,
      LifeWorld.kindness => FidelColors.pink,
      LifeWorld.technology => FidelColors.sky,
      LifeWorld.language => FidelColors.lavender,
    };

IconData _worldIcon(LifeWorld world) => switch (world) {
      LifeWorld.kitchen => Icons.restaurant,
      LifeWorld.kindness => Icons.favorite,
      LifeWorld.technology => Icons.smart_toy,
      LifeWorld.language => Icons.auto_stories,
    };

FidelMascot _friend(LifeWorld world) => switch (world) {
      LifeWorld.kitchen => FidelMascot.buna,
      LifeWorld.kindness => FidelMascot.tera,
      LifeWorld.technology => FidelMascot.anbessa,
      LifeWorld.language => FidelMascot.buna,
    };

Widget _itemArt(LifeItem item, double size) => LifeFoodArt.supports(item)
    ? LifeFoodArt(item, size: size)
    : Icon(_itemIcon(item), size: size, color: FidelColors.forest);

IconData _itemIcon(LifeItem item) => switch (item) {
      LifeItem.oats => Icons.grain,
      LifeItem.water => Icons.water_drop,
      LifeItem.banana => Icons.lunch_dining,
      LifeItem.injera => Icons.circle,
      LifeItem.lentils => Icons.scatter_plot,
      LifeItem.carrot => Icons.eco,
      LifeItem.rice => Icons.rice_bowl,
      LifeItem.beans => Icons.bubble_chart,
      LifeItem.vegetables => Icons.local_florist,
      LifeItem.hello => Icons.waving_hand,
      LifeItem.please => Icons.volunteer_activism,
      LifeItem.thanks => Icons.favorite,
      LifeItem.share => Icons.people,
      LifeItem.wait => Icons.hourglass_empty,
      LifeItem.grab => Icons.back_hand,
      LifeItem.shout => Icons.volume_up,
      LifeItem.listen => Icons.hearing,
      LifeItem.help => Icons.handshake,
      LifeItem.sorry => Icons.sentiment_dissatisfied,
      LifeItem.ignore => Icons.turn_right,
      LifeItem.screen => Icons.monitor,
      LifeItem.keyboard => Icons.keyboard,
      LifeItem.mouse => Icons.mouse,
      LifeItem.speaker => Icons.speaker,
      LifeItem.up => Icons.arrow_upward,
      LifeItem.right => Icons.arrow_forward,
      LifeItem.down => Icons.arrow_downward,
      LifeItem.left => Icons.arrow_back,
      LifeItem.askadult => Icons.family_restroom,
      LifeItem.close => Icons.close,
      LifeItem.click => Icons.touch_app,
      LifeItem.tellname => Icons.badge,
      LifeItem.yogurt ||
      LifeItem.strawberry ||
      LifeItem.bread ||
      LifeItem.avocado ||
      LifeItem.tomato ||
      LifeItem.pasta ||
      LifeItem.peas ||
      LifeItem.chickpeas ||
      LifeItem.potato =>
        Icons.restaurant,
      LifeItem.washhands => Icons.wash,
      LifeItem.mix => Icons.rice_bowl,
      LifeItem.serve => Icons.restaurant_menu,
      LifeItem.settable => Icons.table_restaurant,
      LifeItem.number1 => Icons.looks_one,
      LifeItem.number2 => Icons.looks_two,
      LifeItem.number3 => Icons.looks_3,
      LifeItem.number4 => Icons.looks_4,
      LifeItem.number5 => Icons.looks_5,
      LifeItem.happy => Icons.sentiment_very_satisfied,
      LifeItem.sad => Icons.sentiment_very_dissatisfied,
      LifeItem.worried => Icons.sentiment_neutral,
      LifeItem.angry => Icons.sentiment_dissatisfied,
      LifeItem.breathe => Icons.air,
      LifeItem.invite => Icons.person_add_alt_1,
      LifeItem.playnearby => Icons.sports_soccer,
      LifeItem.askfirst => Icons.question_answer,
      LifeItem.sayno => Icons.pan_tool,
      LifeItem.takebreak => Icons.self_improvement,
      LifeItem.rebuild => Icons.construction,
      LifeItem.askturn => Icons.sync_alt,
      LifeItem.choosetoy => Icons.toys,
      LifeItem.shareidea => Icons.lightbulb,
      LifeItem.givespace => Icons.social_distance,
      LifeItem.checkin => Icons.chat_bubble_outline,
      LifeItem.askhelp => Icons.volunteer_activism,
      LifeItem.floor => Icons.horizontal_rule,
      LifeItem.shelf => Icons.menu_book,
      LifeItem.basket => Icons.shopping_basket,
      LifeItem.storage => Icons.save_rounded,
      LifeItem.processor => Icons.memory,
      LifeItem.circle => Icons.circle,
      LifeItem.square => Icons.square,
      LifeItem.triangle => Icons.change_history,
      LifeItem.diamond => Icons.diamond,
      LifeItem.cup => Icons.local_cafe,
      LifeItem.bed => Icons.bed,
      LifeItem.door => Icons.door_front_door,
      LifeItem.chair => Icons.chair,
      LifeItem.book => Icons.menu_book,
      LifeItem.pencil => Icons.edit,
      LifeItem.bag => Icons.backpack,
      LifeItem.ruler => Icons.straighten,
      LifeItem.sun => Icons.wb_sunny,
      LifeItem.cloud => Icons.cloud,
      LifeItem.rain => Icons.water_drop,
      LifeItem.tree => Icons.park,
      LifeItem.run => Icons.directions_run,
      LifeItem.read => Icons.auto_stories,
      LifeItem.sleep => Icons.bedtime,
      LifeItem.drink => Icons.local_drink,
    };

IconData _techIcon(TechnologyTheme theme) => switch (theme) {
      TechnologyTheme.assembly => Icons.monitor,
      TechnologyTheme.roles => Icons.memory,
      TechnologyTheme.patterns => Icons.category,
      TechnologyTheme.route => Icons.smart_toy,
      TechnologyTheme.debug => Icons.build_circle,
      TechnologyTheme.citizenship => Icons.shield,
    };

Widget _wordArt(LifeItem item, double size) {
  final color = switch (item) {
    LifeItem.sun || LifeItem.banana => FidelColors.sunbeam,
    LifeItem.cloud || LifeItem.rain || LifeItem.water => FidelColors.sky,
    LifeItem.tree || LifeItem.chair || LifeItem.book => FidelColors.mint,
    LifeItem.carrot || LifeItem.tomato => FidelColors.peach,
    LifeItem.bed || LifeItem.sleep || LifeItem.bag => FidelColors.lavender,
    _ => FidelColors.pink,
  };
  return DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: _itemArt(item, size),
    ),
  );
}

IconData _languageIcon(LanguageTheme theme) => switch (theme) {
      LanguageTheme.home => Icons.home_rounded,
      LanguageTheme.school => Icons.school_rounded,
      LanguageTheme.market => Icons.shopping_basket,
      LanguageTheme.weather => Icons.wb_sunny,
      LanguageTheme.actions => Icons.directions_run,
      LanguageTheme.sentences => Icons.auto_stories,
    };
