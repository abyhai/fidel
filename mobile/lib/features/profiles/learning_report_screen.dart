import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/fidel_status_panel.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';
import '../../core/learning/durable_evidence.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/learning/learning_evidence.dart';
import '../../core/progress/learning_report.dart';
import '../../core/storage/profile_providers.dart';
import '../../core/profiles/learning_archive.dart';
import '../../core/progress/weekly_learning.dart';

class LearningReportScreen extends ConsumerStatefulWidget {
  const LearningReportScreen({super.key, required this.profileId});
  final String profileId;
  @override
  ConsumerState<LearningReportScreen> createState() =>
      _LearningReportScreenState();
}

class _ReportData {
  const _ReportData(this.matching, this.activities, this.weekly);
  final LearningReport matching;
  final LearnerEvidenceSummary activities;
  final WeeklyLearning? weekly;
}

class _LearningReportScreenState extends ConsumerState<LearningReportScreen> {
  late Future<_ReportData> report = load();

  Future<_ReportData> load() async {
    final profileId = widget.profileId;
    final repository = await ref.read(profileRepositoryProvider.future);
    final now = ref.read(journeyClockProvider)();
    final matching = await repository.learningReport(profileId, now);
    final evidence = await ref.read(learningEvidenceRepositoryProvider.future);
    final weekly = repository is LearningArchiveRepository
        ? WeeklyLearning(
            await (repository as LearningArchiveRepository)
                .retainedSessions(profileId),
            profileId,
            now)
        : null;
    return _ReportData(
        matching, await evidence.evidenceSummary(profileId), weekly);
  }

  @override
  void didUpdateWidget(covariant LearningReportScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) {
      report = load();
    }
  }

  void retry() {
    // A retained callback also checks the current guard before closing storage.
    if (!ref.read(learningStorageReopenerProvider)()) return;
    setState(() {
      report = load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final amharic = ref.watch(journeyProvider.select(
        (state) => state.snapshot?.preferences.language == AppLanguage.am));
    final busy = ref.watch(learningStorageBusyProvider);
    String tr(String key, [List<Object?> args = const []]) =>
        FidelStrings(amharic).message(key, args);
    return Scaffold(
      appBar: AppBar(title: Text(tr('s_5d4127908ffd'))),
      body: FutureBuilder<_ReportData>(
        future: report,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return FidelStatusPanel(
              leading: const FidelIcon(FidelIconType.heart,
                  size: 36, color: FidelColors.primary),
              message: tr('s_497ffb627a1e'),
              action: FilledButton(
                  onPressed: busy ? null : retry,
                  child: Text(tr('s_a9992d6a5f30'))),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return FidelStatusPanel(
                message: tr('s_21f98704f1e0'), loading: true);
          }
          final matching = data.matching;
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
            children: [
              Center(
                  child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(tr('s_55c1d8d04737'),
                          style: const TextStyle(
                              color: FidelColors.primary,
                              fontSize: 11,
                              letterSpacing: 1.7,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Text(tr('s_42908b8d10ce'),
                          style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 24),
                      Text(tr('s_99e617971ac1'),
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 10),
                      Text(tr('s_592690f89655'),
                          style: const TextStyle(
                              color: FidelColors.muted, height: 1.5)),
                      const SizedBox(height: 16),
                      LayoutBuilder(builder: (context, constraints) {
                        final width = constraints.maxWidth >= 640
                            ? (constraints.maxWidth - 16) / 2
                            : constraints.maxWidth;
                        return Wrap(spacing: 16, runSpacing: 16, children: [
                          for (final kind in [
                            LearningActivityKind.personalizedPractice,
                            LearningActivityKind.detective,
                            LearningActivityKind.familyTrain,
                            LearningActivityKind.wordBuilder
                          ])
                            SizedBox(
                                width: width,
                                child: _ActivityCard(
                                    key: ValueKey(
                                        'report-activity-${kind.name}'),
                                    kind: kind,
                                    summary: data.activities.activities[kind],
                                    amharic: amharic)),
                        ]);
                      }),
                      const SizedBox(height: 16),
                      Text(tr('s_a254dceceb48'),
                          style: const TextStyle(
                              color: FidelColors.muted,
                              fontSize: 13,
                              height: 1.6)),
                      const SizedBox(height: 26),
                      Text(tr('s_3559a38d0877'),
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(data.weekly == null
                          ? tr('s_6f6cacce24ec')
                          : tr('s_c5def2789d79', [
                              data.weekly!.attempts,
                              data.weekly!.independentCorrect,
                              data.weekly!.assistedCorrect,
                              data.weekly!.incorrect,
                              data.weekly!.completed
                            ])),
                      Text(tr('s_191acd891a71')),
                      const SizedBox(height: 20),
                      Text(tr('s_abd62312dc40'),
                          style: Theme.of(context).textTheme.titleLarge),
                      if (data.activities.progress.isEmpty)
                        Text(tr('s_807692a55beb')),
                      for (final row in data.activities.progress.values)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                                '${String.fromCharCode(int.parse(row.target.item.itemId.split('.u').last, radix: 16))} · ${switch (row.target.skill) {
                              LearningSkill.visualMatching =>
                                tr('s_fdb405a49ad3'),
                              LearningSkill.familyOrderSequencing =>
                                tr('s_bfb79dd071b7'),
                              LearningSkill.wordTileSequencing =>
                                tr('s_a18cc7484a09'),
                            }}\n${tr('s_8be783136fa3', [
                                  row.state.independentCorrect,
                                  row.state.assistedCorrect,
                                  row.state.incorrect,
                                  row.state.reviewStage
                                ])}')),
                      const SizedBox(height: 26),
                      Container(
                        key: const ValueKey('report-matching-totals'),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(tr('s_aaf30a0cba1a'),
                                  style:
                                      Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 10),
                              Text(tr('s_bdbef8971a12'),
                                  style: const TextStyle(
                                      color: FidelColors.muted)),
                              const SizedBox(height: 10),
                              Text(tr('s_f3f1c185d38c'),
                                  style: const TextStyle(
                                      color: FidelColors.muted, height: 1.5)),
                              const SizedBox(height: 20),
                              LayoutBuilder(builder: (context, constraints) {
                                final width = constraints.maxWidth >= 560
                                    ? (constraints.maxWidth - 16) / 2
                                    : constraints.maxWidth;
                                return Wrap(
                                    spacing: 16,
                                    runSpacing: 16,
                                    children: [
                                      SizedBox(
                                          width: width,
                                          child: _MetricCard(
                                              icon: FidelIconType.leaf,
                                              value: '${matching.practiced}',
                                              label: tr('s_9f12fbd0fef5',
                                                  [matching.practiced]),
                                              description: tr('s_123e0d2b4a05'),
                                              progress:
                                                  matching.practiced / 231,
                                              color: FidelColors.mint)),
                                      SizedBox(
                                          width: width,
                                          child: _MetricCard(
                                              icon: FidelIconType.spark,
                                              value: '${matching.mastered}',
                                              label: tr('s_0cf52b60c64b',
                                                  [matching.mastered]),
                                              description: tr('s_af1f961001b9'),
                                              progress: matching.mastered / 231,
                                              color: FidelColors.peach)),
                                    ]);
                              }),
                              const SizedBox(height: 20),
                              _ReportPanel(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(tr('s_09b4c9df2627'),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    const SizedBox(height: 16),
                                    Text(
                                        tr('s_6400d29b478c',
                                            [matching.attempts]),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 10),
                                    Text(
                                        matching.accuracy == null
                                            ? tr('s_40442650cb19')
                                            : tr('s_f682785c2ec4', [
                                                (matching.accuracy! * 100)
                                                    .round()
                                              ]),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 8),
                                    Text(tr('s_6d7bbeea64a4'),
                                        style: const TextStyle(
                                            color: FidelColors.muted,
                                            fontSize: 13)),
                                  ])),
                              const SizedBox(height: 20),
                              _ReportPanel(
                                  color: FidelColors.mint,
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          const FidelIcon(FidelIconType.sun,
                                              size: 26,
                                              color: FidelColors.primary),
                                          const SizedBox(width: 12),
                                          Expanded(
                                              child: Text(
                                                  tr('s_3e8bffc22437',
                                                      [matching.due.length]),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleMedium
                                                      ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: FidelColors
                                                              .primary))),
                                        ]),
                                        const SizedBox(height: 14),
                                        if (matching.due.isEmpty)
                                          Text(
                                              matching.attempts == 0
                                                  ? tr('s_f2ff4ff84b89')
                                                  : tr('s_94a726cf22fd'),
                                              style: const TextStyle(
                                                  color: FidelColors.primary))
                                        else
                                          Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                for (final glyph in matching
                                                    .due)
                                                  Container(
                                                      constraints:
                                                          const BoxConstraints(
                                                              minWidth: 50,
                                                              minHeight: 50),
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 12,
                                                          vertical: 6),
                                                      decoration: BoxDecoration(
                                                          color: FidelColors
                                                              .paper,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      14)),
                                                      child: Text(glyph,
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: const TextStyle(
                                                              fontSize: 26,
                                                              color: FidelColors
                                                                  .primary))),
                                              ]),
                                      ])),
                            ]),
                      ),
                      const SizedBox(height: 22),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const FidelIcon(FidelIconType.heart,
                                size: 19, color: FidelColors.muted),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text(tr('s_ab3c57b01913'),
                                    style: const TextStyle(
                                        fontSize: 13,
                                        color: FidelColors.muted,
                                        height: 1.6))),
                          ]),
                    ]),
              ))
            ],
          );
        },
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard(
      {super.key,
      required this.kind,
      required this.summary,
      required this.amharic});
  final LearningActivityKind kind;
  final EvidenceActivitySummary? summary;
  final bool amharic;

  @override
  Widget build(BuildContext context) {
    String tr(String key, [List<Object?> args = const []]) =>
        FidelStrings(amharic).message(key, args);
    final (title, skill, icon, color) = switch (kind) {
      LearningActivityKind.personalizedPractice => (
          tr('s_ccdca2bce8bb'),
          tr('s_f4d8b72639ac'),
          FidelIconType.leaf,
          FidelColors.mint
        ),
      LearningActivityKind.detective => (
          tr('s_81d7f9286060'),
          tr('s_f4d8b72639ac'),
          FidelIconType.search,
          FidelColors.sky
        ),
      LearningActivityKind.familyTrain => (
          tr('s_cfa312857a98'),
          tr('s_bfb79dd071b7'),
          FidelIconType.train,
          FidelColors.peach
        ),
      LearningActivityKind.wordBuilder => (
          tr('s_932d5fbc21db'),
          tr('s_ff1647e9d5b3'),
          FidelIconType.read,
          FidelColors.lavender
        ),
      LearningActivityKind.exploration =>
        throw StateError('Exploration has no assessed report'),
    };
    return _ReportPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(14)),
            child: FidelIcon(icon, size: 24, color: FidelColors.primary)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: FidelColors.primary, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(skill,
              style: const TextStyle(
                  color: FidelColors.muted, fontSize: 13, height: 1.4)),
        ])),
      ]),
      const SizedBox(height: 16),
      if (summary == null)
        Text(tr('s_fa4c7f33342e'),
            style: const TextStyle(color: FidelColors.muted))
      else ...[
        Text(tr('s_6400d29b478c', [summary!.attempts]),
            style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(tr('s_255e25babdf1', [summary!.incorrect])),
        const SizedBox(height: 8),
        Text(tr('s_03d908e2cf7c', [summary!.independentCorrect])),
        const SizedBox(height: 8),
        Text(tr('s_81ce8b8da9aa', [summary!.assistedCorrect])),
        const SizedBox(height: 8),
        Text(tr('s_6526a340c744', [summary!.completedSessions])),
      ],
    ]));
  }
}

class _ReportPanel extends StatelessWidget {
  const _ReportPanel({required this.child, this.color = FidelColors.paper});
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: FidelColors.border)),
      child: child);
}

class _MetricCard extends StatelessWidget {
  const _MetricCard(
      {required this.icon,
      required this.value,
      required this.label,
      required this.description,
      required this.progress,
      required this.color});
  final FidelIconType icon;
  final String value, label, description;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
            color: FidelColors.paper,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: FidelColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(16)),
              child: FidelIcon(icon, size: 26, color: FidelColors.primary)),
          const SizedBox(height: 18),
          Text(value,
              style: const TextStyle(
                  fontSize: 44,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: FidelColors.primary)),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(description,
              style: const TextStyle(fontSize: 13, color: FidelColors.muted)),
          const SizedBox(height: 18),
          ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  color: FidelColors.primary,
                  backgroundColor: FidelColors.border)),
        ]),
      );
}
