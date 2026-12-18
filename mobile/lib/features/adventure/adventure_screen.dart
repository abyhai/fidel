import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/celebration_frame.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_scene.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/learning/learning_evidence.dart';
import '../../core/progress/adventure_progress.dart';
import '../games/personalized_practice.dart';
import '../games/family_train_screen.dart';
import '../reading/reading_screen.dart';
import 'adventure_providers.dart';

String _earnedStars(int count, bool amharic) => amharic
    ? '$count ${count == 1 ? 'የተገኘ ኮከብ' : 'የተገኙ ኮከቦች'}'
    : '$count earned ${count == 1 ? 'star' : 'stars'}';

class AdventureEntry extends ConsumerWidget {
  const AdventureEntry({super.key, required this.amharic});
  final bool amharic;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String tr(String en, String am) => amharic ? am : en;
    final view = ref.watch(adventureViewProvider);
    return Container(
      key: const ValueKey('adventure-entry'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: FidelColors.sunbeam, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Your adventure trail', 'የአንተ የጀብዱ ጉዞ'),
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        view.when(
            loading: () =>
                Text(tr('Opening saved adventures…', 'የተቀመጡ ጀብዱዎችን በመክፈት ላይ…')),
            error: (_, __) => Text(tr('Saved adventures could not be opened.',
                'የተቀመጡ ጀብዱዎችን መክፈት አልተቻለም።')),
            data: (data) => Text(data == null ||
                    data.profile.id != ref.watch(activeChildProvider)
                ? tr('Choose an explorer to begin.', 'ለመጀመር ተጫዋች ምረጥ።')
                : tr(
                    '${_earnedStars(data.rewards.stars, false)} · ${data.rewards.collectibles.length} ${data.rewards.collectibles.length == 1 ? 'treasure' : 'treasures'}',
                    '${_earnedStars(data.rewards.stars, true)} · ${data.rewards.collectibles.length} ስጦታዎች'))),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => AdventureScreen(amharic: amharic))),
            icon: const FidelIcon(FidelIconType.mountain, color: Colors.white),
            label: Text(tr('My adventure map', 'የእኔ የጀብዱ ካርታ'))),
      ]),
    );
  }
}

class AdventureScreen extends ConsumerWidget {
  const AdventureScreen({super.key, required this.amharic});
  final bool amharic;
  String tr(String en, String am) => amharic ? am : en;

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
      appBar: AppBar(title: Text(tr('My adventure map', 'የእኔ የጀብዱ ካርታ'))),
      body: view.when(
          loading: () => Center(
              child: Text(
                  tr('Opening saved adventures…', 'የተቀመጡ ጀብዱዎችን በመክፈት ላይ…'))),
          error: (_, __) => Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(tr(
                        'Saved adventures could not be opened. Please retry.',
                        'የተቀመጡ ጀብዱዎችን መክፈት አልተቻለም። እንደገና ሞክር።')),
                    TextButton(
                        onPressed: ref.watch(learningStorageBusyProvider)
                            ? null
                            : () {
                                if (ref
                                    .read(learningStorageReopenerProvider)()) {
                                  ref.invalidate(adventureViewProvider);
                                }
                              },
                        child: Text(tr('Retry', 'እንደገና ሞክር'))),
                  ]))),
          data: (data) => data == null ||
                  data.profile.id != ref.watch(activeChildProvider)
              ? Center(
                  child: Text(tr('Choose an explorer in Family first.',
                      'መጀመሪያ ከቤተሰብ ውስጥ ተጫዋች ምረጥ።')))
              : ListView(
                  key: const PageStorageKey('adventure-map'),
                  padding: const EdgeInsets.all(20),
                  children: [
                      Text(
                          tr('Explorer ${ref.watch(journeyProvider).snapshot!.profiles.indexWhere((p) => p.id == data.profile.id) + 1}',
                              'ተጫዋች ${ref.watch(journeyProvider).snapshot!.profiles.indexWhere((p) => p.id == data.profile.id) + 1}'),
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      _companion(context, ref, data),
                      const SizedBox(height: 20),
                      Text(tr('Today’s little quests', 'የዛሬ ትንንሽ ጀብዱዎች'),
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(tr(
                          'One finished activity earns one star. Hints are welcome. Replay anytime.',
                          'አንድ የተጠናቀቀ ጨዋታ አንድ ኮከብ ያስገኛል። ፍንጭ መጠቀም ትችላለህ። እንደገና ተጫወት።')),
                      const SizedBox(height: 12),
                      for (final quest in data.quests)
                        _quest(context, ref, data, quest),
                      const SizedBox(height: 20),
                      Text(
                          tr('Your trail · ${data.rewards.collectibles.length} / 4 treasures',
                              'የአንተ ጉዞ · ${data.rewards.collectibles.length} / 4 ስጦታዎች'),
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(tr(
                          'All worlds are open. Your treasures celebrate completed activities.',
                          'ሁሉም ቦታዎች ክፍት ናቸው። ስጦታዎችህ የተጠናቀቁ ጨዋታዎችን ያከብራሉ።')),
                      const SizedBox(height: 12),
                      _worlds(context, ref, data),
                      const SizedBox(height: 24),
                      Text(tr('Treasure Island collection', 'የስጦታ ደሴት ስብስብ'),
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      _collectibles(context, data),
                      const SizedBox(height: 24),
                      Text(tr('Adventure badges', 'የጀብዱ ምልክቶች'),
                          style: Theme.of(context).textTheme.titleLarge),
                      for (final badge in [
                        ('first-adventure', 'First adventure', 'የመጀመሪያ ጀብዱ'),
                        (
                          'three-world-explorer',
                          'Three-world explorer',
                          'የሶስት ቦታዎች ተጓዥ'
                        ),
                        ('returning-explorer', 'Ten adventures', 'አስር ጀብዱዎች')
                      ])
                        ListTile(
                            leading: FidelIcon(
                                data.rewards.badges.contains(badge.$1)
                                    ? FidelIconType.check
                                    : FidelIconType.spark),
                            title: Text(tr(badge.$2, badge.$3)),
                            subtitle: Text(
                                data.rewards.badges.contains(badge.$1)
                                    ? tr('Earned', 'ተገኝቷል')
                                    : tr('Keep exploring at your own pace',
                                        'በራስህ ፍጥነት ተጫወት'))),
                    ])),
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
                            ? tr('Let’s explore together!', 'አብረን እንጫወት!')
                            : tr('You kept going. Well done!',
                                'ቀጥለሃል። በጣም ጥሩ!')),
                      ]),
                ])));
  }

  Widget _quest(BuildContext context, WidgetRef ref, AdventureViewData data,
      AdventureQuest quest) {
    final (title, am, icon) = switch (quest.activity) {
      LearningActivityKind.familyTrain => (
          'Finish a Family Train',
          'የፊደል ባቡር ጨዋታ ጨርስ',
          FidelIconType.train
        ),
      LearningActivityKind.wordBuilder => (
          'Finish a tile-copy word',
          'የቃላት ማዛመድ ጨዋታ ጨርስ',
          FidelIconType.read
        ),
      _ => ('Finish a matching practice', 'የማዛመድ ልምምድ ጨርስ', FidelIconType.play),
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
                    child: Text(tr(title, am),
                        style: Theme.of(context).textTheme.titleMedium))
              ]),
              if (quest.completed) Text(tr('Completed today', 'ዛሬ ተጠናቋል')),
              const SizedBox(height: 8),
              FilledButton(
                  onPressed: ref.watch(learningStorageBusyProvider)
                      ? null
                      : () => open(context, ref, data, quest.activity),
                  child: Text(quest.completed
                      ? tr('Play again', 'እንደገና ተጫወት')
                      : tr('Let’s play', 'እንጫወት'))),
            ])));
  }

  Widget _worlds(BuildContext context, WidgetRef ref, AdventureViewData data) =>
      LayoutBuilder(builder: (context, box) {
        int completedWorld(LearningActivityKind kind) =>
            (data.rewards.completions[kind] ?? 0) +
            (kind == LearningActivityKind.personalizedPractice
                ? data.rewards.completions[LearningActivityKind.detective] ?? 0
                : 0);
        final width =
            box.maxWidth >= 700 ? (box.maxWidth - 14) / 2 : box.maxWidth;
        return Wrap(spacing: 14, runSpacing: 14, children: [
          for (final world in [
            (
              FidelWorld.mountain,
              'Fidel Mountain',
              'የፊደል ተራራ',
              LearningActivityKind.familyTrain
            ),
            (
              FidelWorld.market,
              'Magic Market',
              'የጨዋታ ገበያ',
              LearningActivityKind.personalizedPractice
            ),
            (
              FidelWorld.forest,
              'Story Forest',
              'የንባብ ደን',
              LearningActivityKind.wordBuilder
            )
          ])
            SizedBox(
                width: width,
                child: Card(
                    child: Column(children: [
                  SizedBox(height: 140, child: FidelScene(world: world.$1)),
                  Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(children: [
                        Text(tr(world.$2, world.$3),
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(tr(
                            '${completedWorld(world.$4)} completed activities',
                            '${completedWorld(world.$4)} የተጠናቀቁ ጨዋታዎች')),
                        TextButton(
                            onPressed: ref.watch(learningStorageBusyProvider)
                                ? null
                                : () => open(context, ref, data, world.$4),
                            child: Text(tr('Explore', 'ተጫወት'))),
                      ])),
                ]))),
          SizedBox(
              width: width,
              child: Card(
                  child: Column(children: [
                const SizedBox(
                    height: 140, child: FidelScene(world: FidelWorld.island)),
                Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      Text(tr('Treasure Island', 'የስጦታ ደሴት'),
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(tr(
                          '${data.rewards.collectibles.length} / 4 treasures earned',
                          '${data.rewards.collectibles.length} / 4 ስጦታዎች ተገኝተዋል'))
                    ])),
              ]))),
        ]);
      });

  Widget _collectibles(BuildContext context, AdventureViewData data) =>
      LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth >= 600
            ? (box.maxWidth - 36) / 4
            : (box.maxWidth - 12) / 2;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (var i = 0; i < 4; i++)
            SizedBox(
                width: width,
                child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color:
                            data.rewards.stars >= AdventureRewards.thresholds[i]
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
                          tr(
                              [
                                'Highland leaf',
                                'Market sunshine',
                                'Forest book',
                                'Island sparkle'
                              ][i],
                              [
                                'የተራራ ቅጠል',
                                'የገበያ ፀሐይ',
                                'የደን መጽሐፍ',
                                'የደሴት ብልጭታ'
                              ][i]),
                          textAlign: TextAlign.center),
                      Text(
                          data.rewards.stars >= AdventureRewards.thresholds[i]
                              ? tr('Earned', 'ተገኝቷል')
                              : tr(
                                  'After ${AdventureRewards.thresholds[i]} completed activities',
                                  'ከ${AdventureRewards.thresholds[i]} የተጠናቀቁ ጨዋታዎች በኋላ'),
                          textAlign: TextAlign.center),
                    ]))),
        ]);
      });
}
