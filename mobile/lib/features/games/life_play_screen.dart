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

/// Saves participation flags, never assessed answers or mastery.
class LifePlayScreen extends ConsumerStatefulWidget {
  const LifePlayScreen(
      {super.key, required this.profile, required this.amharic});
  final ChildProfile profile;
  final bool amharic;

  @override
  ConsumerState<LifePlayScreen> createState() => _LifePlayScreenState();
}

class _LifePlayScreenState extends ConsumerState<LifePlayScreen> {
  late final LifePlaySession play = LifePlaySession(widget.profile.ageBand);
  LifeWorld selectedWorld = LifeWorld.kitchen;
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
              constraints: const BoxConstraints(maxWidth: 760),
              child: unavailable
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(tr('life.learner_changed')),
                    )
                  : ListView(
                      key: ValueKey(
                          (play.mission?.id, play.stepIndex, play.finished)),
                      padding: const EdgeInsets.all(20),
                      children: [
                        if (saved != null) ...[
                          _rewards(savedStars),
                          const SizedBox(height: 16),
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

  Widget _rewards(int savedStars) => Card(
        color: FidelColors.sunbeam,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.star_rounded, color: FidelColors.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tr('life.play_stars', [play.stars]))),
                ],
              ),
              Text(tr('life.saved_stars', [savedStars])),
              Text(tr('life.reward_rule')),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value:
                    ((play.stars + savedStars) / 6).clamp(0.0, 1.0).toDouble(),
              ),
            ],
          ),
        ),
      );

  List<Widget> _map(int savedStars, bool busy) => [
        Text(tr('life.welcome'), style: Theme.of(context).textTheme.titleLarge),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final world in LifeWorld.values)
              ChoiceChip(
                key: ValueKey('life-world-${world.name}'),
                avatar: Icon(_worldIcon(world), color: FidelColors.forest),
                label: Text(tr('life.world.${world.name}')),
                selected: selectedWorld == world,
                onSelected:
                    busy ? null : (_) => act(() => selectedWorld = world),
              ),
          ],
        ),
        if (selectedWorld == LifeWorld.kitchen) ...[
          const SizedBox(height: 12),
          _chefProgress(),
          for (final meal in KitchenMeal.values) ...[
            const SizedBox(height: 20),
            Text(tr('life.kitchen.meal.${meal.name}'),
                style: Theme.of(context).textTheme.titleLarge),
            for (final mission in lifeMissions.where((m) => m.meal == meal))
              _missionTile(mission, savedStars, busy),
          ],
        ] else if (selectedWorld == LifeWorld.kindness) ...[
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
          for (final mission
              in lifeMissions.where((m) => m.world == selectedWorld))
            _missionTile(mission, savedStars, busy),
        ],
      ];

  Widget _chefProgress() {
    final count = play.kitchenRecipes;
    final badge = count >= 9
        ? 'life.kitchen.chef.master'
        : count >= 6
            ? 'life.kitchen.chef.builder'
            : count >= 3
                ? 'life.kitchen.chef.explorer'
                : 'life.kitchen.chef.start';
    return Card(
      color: FidelColors.peach,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.emoji_events,
                  color: FidelColors.primary, size: 32),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(tr(badge),
                      style: Theme.of(context).textTheme.titleLarge)),
            ]),
            Text(tr('life.kitchen.recipes_done', [count, 9])),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: count / 9),
            const SizedBox(height: 8),
            Text(tr('life.kitchen.milestones')),
          ],
        ),
      ),
    );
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
            Text(tr('life.garden.title'),
                style: Theme.of(context).textTheme.titleLarge),
            Text(tr(badge)),
            const SizedBox(height: 8),
            Text(tr('life.garden.flowers', [count, 9]),
                key: const ValueKey('life-garden-progress')),
            const SizedBox(height: 8),
            LifeGardenFlowers(count: count),
            const SizedBox(height: 8),
            Text(tr('life.garden.milestones')),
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
            leading: mission.garden != null
                ? Icon(kindnessThemeIcon(mission.garden!), size: 32)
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
                  if (mission.world != LifeWorld.kitchen &&
                      mission.id != LifeMissionId.robot)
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
                MascotImage(mascot: _friend(mission.world), size: 76),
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
                if (mission.id == LifeMissionId.robot)
                  _robotBoard(index + (correct ? 1 : 0)),
                if (play.hinted ||
                    widget.profile.ageBand == AgeBand.toddler) ...[
                  if (step.scene != null) Text(tr('life.garden.model')),
                  _picture(step.correct),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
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
            onPressed: busy ? null : () => act(() => play.hinted = true),
            child: Text(tr('life.hint')),
          ),
      ],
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
    };

IconData _worldIcon(LifeWorld world) => switch (world) {
      LifeWorld.kitchen => Icons.restaurant,
      LifeWorld.kindness => Icons.favorite,
      LifeWorld.technology => Icons.smart_toy,
    };

FidelMascot _friend(LifeWorld world) => switch (world) {
      LifeWorld.kitchen => FidelMascot.buna,
      LifeWorld.kindness => FidelMascot.tera,
      LifeWorld.technology => FidelMascot.anbessa,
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
    };
