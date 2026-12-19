import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/celebration_frame.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_scene.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/fidel_status_panel.dart';
import '../../core/design/mascot.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/learning/learning_evidence.dart';
import '../../core/progress/adventure_progress.dart';
import '../games/personalized_practice.dart';
import '../games/family_train_screen.dart';
import '../reading/reading_screen.dart';
import 'adventure_providers.dart';

String _earnedStars(int count, bool amharic) =>
    FidelStrings(amharic).earnedStars(count);

class AdventureEntry extends ConsumerWidget {
  const AdventureEntry({super.key, required this.amharic});
  final bool amharic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String tr(String key, [List<Object?> args = const []]) =>
        FidelStrings(amharic).message(key, args);
    final view = ref.watch(adventureViewProvider);
    return Container(
      key: const ValueKey('adventure-entry'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: FidelColors.sunbeam, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('s_d6f2ce26504d'),
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        view.when(
            loading: () => Text(tr('s_e48512e41720')),
            error: (_, __) => Text(tr('s_58dd94b84545')),
            data: (data) => Text(data == null ||
                    data.profile.id != ref.watch(activeChildProvider)
                ? tr('s_2ef2ae9964f6')
                : FidelStrings(amharic).adventureSummary(
                    data.rewards.stars, data.rewards.collectibles.length))),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => AdventureScreen(amharic: amharic))),
            icon: const FidelIcon(FidelIconType.mountain, color: Colors.white),
            label: Text(tr('s_caa61fbb459c'))),
      ]),
    );
  }
}

class AdventureScreen extends ConsumerWidget {
  const AdventureScreen({super.key, required this.amharic});
  final bool amharic;
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(amharic).message(key, args);

  Future<void> open(BuildContext context, WidgetRef ref, AdventureViewData data,
      LearningActivityKind activity) async {
    if (ref.read(activeChildProvider) != data.profile.id ||
        ref.read(learningStorageBusyProvider)) {
      return;
    }
    final Widget child = switch (activity) {
      LearningActivityKind.familyTrain => FamilyTrainScreen(amharic: amharic),
      LearningActivityKind.wordBuilder => ReadingScreen(amharic: amharic),
      _ => PersonalizedPractice(amharic: amharic),
    };
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => child));
    if (context.mounted) {
      ref.invalidate(adventureViewProvider);
      ref.invalidate(homeRecommendationProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(adventureViewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('s_caa61fbb459c'))),
      body: view.when(
          loading: () =>
              FidelStatusPanel(message: tr('s_e48512e41720'), loading: true),
          error: (_, __) => FidelStatusPanel(
                message: tr('s_9f894eaa6eec'),
                action: TextButton(
                    onPressed: ref.watch(learningStorageBusyProvider)
                        ? null
                        : () {
                            if (ref.read(learningStorageReopenerProvider)()) {
                              ref.invalidate(adventureViewProvider);
                            }
                          },
                    child: Text(tr('s_517826a5aef0'))),
              ),
          data: (data) => data == null ||
                  data.profile.id != ref.watch(activeChildProvider)
              ? FidelStatusPanel(message: tr('s_12bc4b270eaa'))
              : SafeArea(
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1160),
                          child: ListView(
                              key: const PageStorageKey('adventure-map'),
                              padding: const EdgeInsets.all(20),
                              children: [
                                Text(
                                    tr('s_6d0b3c9c51f2', [
                                      ref
                                              .watch(journeyProvider)
                                              .snapshot!
                                              .profiles
                                              .indexWhere((p) =>
                                                  p.id == data.profile.id) +
                                          1
                                    ]),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                const SizedBox(height: 12),
                                _companion(context, ref, data),
                                const SizedBox(height: 20),
                                Text(tr('s_569d94912892'),
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                Text(tr('s_2b919afc1167')),
                                const SizedBox(height: 12),
                                _AdventureGrid(
                                  minTileWidth: 320,
                                  maxColumns: 3,
                                  children: [
                                    for (final quest in data.quests)
                                      _quest(context, ref, data, quest),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                Text(
                                    tr('s_08d4e388170b',
                                        [data.rewards.collectibles.length]),
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                Text(tr('s_3c36fb3457a5')),
                                const SizedBox(height: 12),
                                _worlds(context, ref, data),
                                const SizedBox(height: 24),
                                Text(tr('s_c5a0e2fd0eef'),
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                const SizedBox(height: 12),
                                _collectibles(context, data),
                                const SizedBox(height: 24),
                                Text(tr('s_d0e0b59dd1d3'),
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                for (final badge in [
                                  ('first-adventure', tr('s_f87c53cec15a')),
                                  (
                                    'three-world-explorer',
                                    tr('s_3b3ccb44431f')
                                  ),
                                  ('returning-explorer', tr('s_17477335aec2'))
                                ])
                                  ListTile(
                                      leading: FidelIcon(
                                          data.rewards.badges.contains(badge.$1)
                                              ? FidelIconType.check
                                              : FidelIconType.spark),
                                      title: Text(badge.$2),
                                      subtitle: Text(
                                          data.rewards.badges.contains(badge.$1)
                                              ? tr('s_c32db65a888e')
                                              : tr('s_d487c6b26639'))),
                              ]))))),
    );
  }

  Widget _companion(
      BuildContext context, WidgetRef ref, AdventureViewData data) {
    final companion = ref
        .watch(journeyProvider)
        .snapshot
        ?.activeLearnerPreferences
        ?.companion;
    final friend = FidelMascot.values
            .where((m) => m.name == companion?.name)
            .firstOrNull ??
        FidelMascot.buna;
    return CelebrationFrame(
        key: ValueKey('${data.profile.id}:${data.rewards.stars}'),
        celebrate: data.rewards.stars > 0,
        child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: FidelColors.mint,
                borderRadius: BorderRadius.circular(28)),
            child: Wrap(
                spacing: 16,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  MascotImage(mascot: friend, size: 96),
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_earnedStars(data.rewards.stars, amharic),
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(data.rewards.stars == 0
                            ? tr('s_6454f6ef4208')
                            : tr('s_87e57683d70a')),
                      ]),
                ])));
  }

  Widget _quest(BuildContext context, WidgetRef ref, AdventureViewData data,
      AdventureQuest quest) {
    final (title, icon) = switch (quest.activity) {
      LearningActivityKind.familyTrain => (
          tr('s_969b40802cbf'),
          FidelIconType.train
        ),
      LearningActivityKind.wordBuilder => (
          tr('s_369479378712'),
          FidelIconType.read
        ),
      _ => (tr('s_bfaebedd0d21'), FidelIconType.play),
    };
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                FidelIcon(quest.completed ? FidelIconType.check : icon),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(title,
                        style: Theme.of(context).textTheme.titleMedium))
              ]),
              if (quest.completed) Text(tr('s_8c131fd18406')),
              const SizedBox(height: 8),
              FilledButton(
                  onPressed: ref.watch(learningStorageBusyProvider)
                      ? null
                      : () => open(context, ref, data, quest.activity),
                  child: Text(quest.completed
                      ? tr('s_3b069a154712')
                      : tr('s_18f2cc1ca62b'))),
            ])));
  }

  Widget _worlds(BuildContext context, WidgetRef ref, AdventureViewData data) {
    int completedWorld(LearningActivityKind kind) =>
        (data.rewards.completions[kind] ?? 0) +
        (kind == LearningActivityKind.personalizedPractice
            ? data.rewards.completions[LearningActivityKind.detective] ?? 0
            : 0);
    return _AdventureGrid(minTileWidth: 320, maxColumns: 2, children: [
      for (final world in [
        (
          FidelWorld.mountain,
          tr('s_31c8e8df06e5'),
          LearningActivityKind.familyTrain
        ),
        (
          FidelWorld.market,
          tr('s_90a83720e891'),
          LearningActivityKind.personalizedPractice
        ),
        (
          FidelWorld.forest,
          tr('s_80cfddcbc917'),
          LearningActivityKind.wordBuilder
        )
      ])
        _worldCard(context,
            world: world.$1,
            title: world.$2,
            caption: tr('s_408015895b5a', [completedWorld(world.$3)]),
            onExplore: ref.watch(learningStorageBusyProvider)
                ? null
                : () => open(context, ref, data, world.$3)),
      _worldCard(context,
          world: FidelWorld.island,
          title: tr('s_6e8bb117b1b1'),
          caption: tr('s_05f90fb8a5ee', [data.rewards.collectibles.length]),
          showExplore: false),
    ]);
  }

  Widget _worldCard(BuildContext context,
          {required FidelWorld world,
          required String title,
          required String caption,
          bool showExplore = true,
          VoidCallback? onExplore}) =>
      Card(
        key: ValueKey('adventure-world-${world.name}'),
        clipBehavior: Clip.antiAlias,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(aspectRatio: 440 / 290, child: FidelScene(world: world)),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 132),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge),
                Text(caption, textAlign: TextAlign.center),
                if (showExplore)
                  TextButton(
                      onPressed: onExplore, child: Text(tr('s_82eed9b42694'))),
              ]),
            ),
          ),
        ]),
      );

  Widget _collectibles(BuildContext context, AdventureViewData data) =>
      _AdventureGrid(minTileWidth: 200, maxColumns: 4, gap: 12, children: [
        for (var i = 0; i < 4; i++)
          Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: data.rewards.stars >= AdventureRewards.thresholds[i]
                      ? FidelColors.lavender
                      : FidelColors.paper,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: FidelColors.border)),
              child: Column(children: [
                FidelIcon(
                    [
                      FidelIconType.leaf,
                      FidelIconType.sun,
                      FidelIconType.read,
                      FidelIconType.spark
                    ][i],
                    size: 48),
                const SizedBox(height: 12),
                Text(
                    [
                      tr('s_8b10eab650f4'),
                      tr('s_6146ee033da2'),
                      tr('s_9d447512dfaf'),
                      tr('s_d243cf1d85ae'),
                    ][i],
                    textAlign: TextAlign.center),
                Text(
                    data.rewards.stars >= AdventureRewards.thresholds[i]
                        ? tr('s_c32db65a888e')
                        : tr(
                            's_67fd921ee247', [AdventureRewards.thresholds[i]]),
                    textAlign: TextAlign.center),
              ])),
      ]);
}

/// Content-sized cards reduce columns for large text without fixed heights.
class _AdventureGrid extends StatelessWidget {
  const _AdventureGrid(
      {required this.children,
      required this.minTileWidth,
      required this.maxColumns,
      this.gap = 14});
  final List<Widget> children;
  final double minTileWidth, gap;
  final int maxColumns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final textScale =
            (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(1.0, 1.5);
        final columns =
            ((box.maxWidth + gap) / (minTileWidth * textScale + gap))
                .floor()
                .clamp(1, maxColumns);
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final child in children) SizedBox(width: width, child: child),
        ]);
      });
}
