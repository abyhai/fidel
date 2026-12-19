import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/celebration_frame.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/games/life_play.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/localization/fidel_language_scope.dart';
import '../../core/localization/fidel_strings.dart';
import '../../core/profiles/child_profile.dart';
import '../adventure/adventure_providers.dart';
import 'life_food_art.dart';

/// No learner writes, timers, microphone, external requests, or assessments.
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
  bool retired = false;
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
    ref.listen(restoredJourneyRevisionProvider, (_, __) {
      setState(() => retired = true);
    });
    final profile = ref.watch(journeyProvider).snapshot?.activeProfile;
    final busy = ref.watch(learningStorageBusyProvider);
    final view = ref.watch(adventureViewProvider).asData?.value;
    final savedStars = view?.profile.id == widget.profile.id
        ? view!.rewards.stars
        : 0;
    final unavailable = retired ||
        profile?.id != widget.profile.id ||
        profile?.ageBand != widget.profile.ageBand;
    return Scaffold(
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
                    key: ValueKey((
                      play.mission?.id,
                      play.stepIndex,
                      play.finished
                    )),
                    padding: const EdgeInsets.all(20),
                    children: [
                      _rewards(
                          savedStars, view?.profile.id == widget.profile.id),
                      const SizedBox(height: 16),
                      if (busy) Text(tr('life.wait_storage')),
                      if (play.mission == null)
                        ..._map(savedStars, busy)
                      else
                        ..._mission(play.mission!, busy),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _rewards(int savedStars, bool available) => Card(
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
              Text(available
                  ? tr('life.saved_stars', [savedStars])
                  : tr('life.stars_unavailable')),
              Text(tr('life.reward_rule')),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: ((play.stars + savedStars) / 6)
                    .clamp(0.0, 1.0)
                    .toDouble(),
              ),
            ],
          ),
        ),
      );

  List<Widget> _map(int savedStars, bool busy) => [
        Text(tr('life.welcome'), style: Theme.of(context).textTheme.titleLarge),
        Text(tr('life.welcome_detail')),
        for (final world in LifeWorld.values) ...[
          const SizedBox(height: 20),
          Text(tr('life.world.${world.name}'),
              style: Theme.of(context).textTheme.titleLarge),
          for (final mission in lifeMissions.where((m) => m.world == world))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Card(
                color: _worldColor(world),
                child: ListTile(
                  key: ValueKey('life-mission-${mission.id.name}'),
                  leading: Icon(_worldIcon(world), size: 32),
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
                      : () => act(() => play.begin(mission, savedStars)),
                ),
              ),
            ),
        ],
      ];

  List<Widget> _mission(LifeMission mission, bool busy) {
    final index = play.stepIndex;
    final step = play.step!;
    final correct = play.feedback == LifeFeedback.correct;
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: busy ? null : () => act(play.backToMap),
          icon: const Icon(Icons.arrow_back),
          label: Text(tr('life.map')),
        ),
      ),
      Text(tr(mission.titleKey),
          style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 12),
      if (play.finished)
        CelebrationFrame(
          key: ValueKey(mission.id),
          child: Card(
            color: _worldColor(mission.world),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  MascotImage(mascot: _friend(mission.world), size: 100),
                  Text(tr('life.completed'),
                      style: Theme.of(context).textTheme.titleLarge),
                  if (mission.world == LifeWorld.kitchen) _ingredients(mission),
                  if (mission.id == LifeMissionId.robot) _robotBoard(3),
                  if (mission.world != LifeWorld.kitchen &&
                      mission.id != LifeMissionId.robot)
                    Icon(_worldIcon(mission.world), size: 64),
                  Text(tr(mission.resultKey), textAlign: TextAlign.center),
                  if (mission.world == LifeWorld.kitchen) ...[
                    const SizedBox(height: 12),
                    Text(tr('life.parent_note'), textAlign: TextAlign.center),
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
        Text(tr('life.step_count', [index + 1, mission.steps.length])),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: index / mission.steps.length),
        const SizedBox(height: 12),
        Card(
          color: _worldColor(mission.world),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                MascotImage(mascot: _friend(mission.world), size: 76),
                Text(tr(step.prompt),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge),
                if (mission.world == LifeWorld.kitchen) _ingredients(mission),
                if (mission.id == LifeMissionId.robot)
                  _robotBoard(index + (correct ? 1 : 0)),
                if (play.hinted || widget.profile.ageBand == AgeBand.toddler)
                  _picture(step.correct),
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
                  : () => act(() => play.choose(mission.id, index, item)),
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
        if (correct)
          FilledButton(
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
    final count = play.finished
        ? mission.steps.length
        : play.stepIndex + (play.feedback == LifeFeedback.correct ? 1 : 0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          const Icon(Icons.rice_bowl, size: 48, color: FidelColors.primary),
          Text(tr('life.bowl', [count, mission.steps.length])),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final step in mission.steps.take(count))
                Chip(
                  avatar: _itemArt(step.correct, 24),
                  label: Text(itemName(step.correct)),
                ),
            ],
          ),
        ],
      ),
    );
  }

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
    };
