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
    String tr(String en, String am) => amharic ? am : en;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Learning report', 'የመማር ሪፖርት'))),
      body: FutureBuilder<_ReportData>(
        future: report,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return FidelStatusPanel(
              leading: const FidelIcon(FidelIconType.heart,
                  size: 36, color: FidelColors.primary),
              message: tr(
                  'The report could not be opened. Your saved progress has not been reset.',
                  'ሪፖርቱን መክፈት አልተቻለም። የተቀመጠው እድገት አልተሰረዘም።'),
              action: FilledButton(
                  onPressed: busy ? null : retry,
                  child: Text(tr('Retry report', 'ሪፖርቱን እንደገና ክፈት'))),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return FidelStatusPanel(
                message:
                    tr('Opening saved progress…', 'የተቀመጠውን እድገት በመክፈት ላይ…'),
                loading: true);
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
                      Text(
                          tr('ONE LITTLE STEP AT A TIME',
                              'አንድ ትንሽ እርምጃ በአንድ ጊዜ'),
                          style: const TextStyle(
                              color: FidelColors.primary,
                              fontSize: 11,
                              letterSpacing: 1.7,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Text(
                          tr('Watch their confidence grow.',
                              'እምነታቸው ሲያድግ ይመልከቱ።'),
                          style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 24),
                      Text(tr('Recorded activities', 'የተመዘገቡ ልምምዶች'),
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 10),
                      Text(
                          tr('These totals cover activities played after this update. Earlier matching progress is preserved below.',
                              'እነዚህ ድምሮች ከዚህ ማሻሻያ በኋላ የተጫወቱ ልምምዶችን ያካትታሉ። የቀድሞው የማዛመድ እድገት ከታች ተጠብቋል።'),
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
                      Text(
                          tr('Independent correct means no hint or earlier incorrect answer for that prompt. Activity counts describe the tasks shown; copying word tiles does not establish reading comprehension, pronunciation or independent spelling.',
                              'ያለ እገዛ ትክክለኛ ማለት ለዚያ ጥያቄ ፍንጭ ወይም ቀደም ያለ የተሳሳተ መልስ አልነበረም ማለት ነው። የቃል ፊደሎችን መቅዳት የንባብ ግንዛቤን፣ አጠራርን ወይም ያለ እገዛ ፊደል ማስቀመጥን አያረጋግጥም።'),
                          style: const TextStyle(
                              color: FidelColors.muted,
                              fontSize: 13,
                              height: 1.6)),
                      const SizedBox(height: 26),
                      Text(
                          tr('Last seven days · retained observations',
                              'ያለፉት ሰባት ቀናት · የተቀመጡ ምልከታዎች'),
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(data.weekly == null
                          ? tr('Detailed history is unavailable.',
                              'ዝርዝር ታሪክ አይገኝም።')
                          : tr(
                              '${data.weekly!.attempts} answers · ${data.weekly!.independentCorrect} independent correct · ${data.weekly!.assistedCorrect} assisted correct · ${data.weekly!.incorrect} incorrect · ${data.weekly!.completed} completed activities',
                              '${data.weekly!.attempts} መልሶች · ${data.weekly!.independentCorrect} ያለ እገዛ ትክክል · ${data.weekly!.assistedCorrect} በእገዛ ትክክል · ${data.weekly!.incorrect} የተሳሳቱ · ${data.weekly!.completed} የተጠናቀቁ ተግባራት')),
                      Text(tr(
                          'Detailed sessions expire after 90 days and are excluded from summary backups. No dated history is inferred from older totals. Specific confusion pairs are not measured; selected wrong answers are not collected.',
                          'ዝርዝር ታሪክ ከ90 ቀናት በኋላ ይወገዳል፤ በድምር ቅጂ ውስጥ አይካተትም። የተመረጡ የተሳሳቱ ፊደሎች አይሰበሰቡም።')),
                      const SizedBox(height: 20),
                      Text(tr('Observed skill targets', 'የታዩ የክህሎት ግቦች'),
                          style: Theme.of(context).textTheme.titleLarge),
                      if (data.activities.progress.isEmpty)
                        Text(tr(
                            'No target evidence yet.', 'እስካሁን የግብ ማስረጃ የለም።')),
                      for (final row in data.activities.progress.values)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                                '${String.fromCharCode(int.parse(row.target.item.itemId.split('.u').last, radix: 16))} · ${switch (row.target.skill) {
                              LearningSkill.visualMatching =>
                                tr('Visual matching', 'በእይታ ማዛመድ'),
                              LearningSkill.familyOrderSequencing => tr(
                                  'Family-order sequencing',
                                  'የፊደል ቤተሰብ ቅደም ተከተል'),
                              LearningSkill.wordTileSequencing => tr(
                                  'Copying shown word tiles',
                                  'የታዩ የቃል ፊደሎችን መቅዳት'),
                            }}\n${tr('${row.state.independentCorrect} independent correct · ${row.state.assistedCorrect} assisted correct · ${row.state.incorrect} incorrect · review stage ${row.state.reviewStage} (provisional)', '${row.state.independentCorrect} ያለ እገዛ ትክክል · ${row.state.assistedCorrect} በእገዛ ትክክል · ${row.state.incorrect} የተሳሳቱ · የክለሳ ደረጃ ${row.state.reviewStage} (ጊዜያዊ)')}')),
                      const SizedBox(height: 26),
                      Container(
                        key: const ValueKey('report-matching-totals'),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                  tr('Matching practice totals',
                                      'የማዛመድ ልምምድ ድምሮች'),
                                  style:
                                      Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 10),
                              Text(
                                  tr('Visual matching progress',
                                      'የቅርጽ ማዛመድ እድገት'),
                                  style: const TextStyle(
                                      color: FidelColors.muted)),
                              const SizedBox(height: 10),
                              Text(
                                  tr('This includes earlier matching progress and new My practice answers. New practice answers also appear above, so these sections must not be added together.',
                                      'ይህ የቀድሞውን የማዛመድ እድገት እና አዲስ የእኔ ልምምድ መልሶችን ይዟል። አዲሶቹ መልሶች ከላይም ስለሚታዩ የክፍሎቹን ድምሮች አንድ ላይ አይደምሩ።'),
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
                                              label: tr(
                                                  'Practiced: ${matching.practiced} / 231',
                                                  'የተለማመዱ፦ ${matching.practiced} / 231'),
                                              description: tr(
                                                  'Letters with submitted matching answers',
                                                  'የማዛመድ መልስ የተሰጠባቸው ፊደሎች'),
                                              progress:
                                                  matching.practiced / 231,
                                              color: FidelColors.mint)),
                                      SizedBox(
                                          width: width,
                                          child: _MetricCard(
                                              icon: FidelIconType.spark,
                                              value: '${matching.mastered}',
                                              label: tr(
                                                  'Provisional matching milestone: ${matching.mastered} / 231',
                                                  'ጊዜያዊ የማዛመድ ደረጃ፦ ${matching.mastered} / 231'),
                                              description: tr(
                                                  'Three consecutive independent matches; not confirmed mastery',
                                                  'ሦስት ተከታታይ ያለ እገዛ ትክክለኛ ማዛመዶች'),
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
                                    Text(tr('A closer look', 'በቅርበት እንመልከት'),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    const SizedBox(height: 16),
                                    Text(
                                        tr('Submitted answers: ${matching.attempts}',
                                            'የተሰጡ መልሶች፦ ${matching.attempts}'),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 10),
                                    Text(
                                        matching.accuracy == null
                                            ? tr('Accuracy: No attempts yet',
                                                'ትክክለኛነት፦ እስካሁን መልስ የለም')
                                            : tr(
                                                'Accuracy: ${(matching.accuracy! * 100).round()}%',
                                                'ትክክለኛነት፦ ${(matching.accuracy! * 100).round()}%'),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 8),
                                    Text(
                                        tr('Accuracy includes assisted correct answers.',
                                            'ትክክለኛነት በእገዛ የተሰጡ ትክክለኛ መልሶችንም ያካትታል።'),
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
                                                  tr('Due for review: ${matching.due.length}',
                                                      'ለክለሳ የደረሱ፦ ${matching.due.length}'),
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
                                                  ? tr(
                                                      'Their first little adventure is still ahead.',
                                                      'የመጀመሪያው ትንሽ ጉዞ ገና ይጠብቃል።')
                                                  : tr(
                                                      'No letters are due right now. A lovely moment to explore something new.',
                                                      'አሁን ለክለሳ የደረሰ ፊደል የለም። አዲስ ነገር ለማሰስ ጥሩ ጊዜ ነው።'),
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
                                child: Text(
                                    tr('Use My practice to review these letters. Matching progress does not establish reading or pronunciation proficiency.',
                                        'እነዚህን ፊደሎች ለመከለስ የእኔ ልምምድን ይጠቀሙ። የማዛመድ እድገት የንባብ ወይም የአጠራር ችሎታን አያረጋግጥም።'),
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
    String tr(String en, String am) => amharic ? am : en;
    final (title, skill, icon, color) = switch (kind) {
      LearningActivityKind.personalizedPractice => (
          tr('My practice', 'የእኔ ልምምድ'),
          tr('Visual matching', 'የፊደል ቅርጽ ማዛመድ'),
          FidelIconType.leaf,
          FidelColors.mint
        ),
      LearningActivityKind.detective => (
          tr('Fidel Detective', 'የፊደል መርማሪ'),
          tr('Visual matching', 'የፊደል ቅርጽ ማዛመድ'),
          FidelIconType.search,
          FidelColors.sky
        ),
      LearningActivityKind.familyTrain => (
          tr('Family Train', 'የፊደል ባቡር'),
          tr('Family-order sequencing', 'የፊደል ቤተሰብ ቅደም ተከተል'),
          FidelIconType.train,
          FidelColors.peach
        ),
      LearningActivityKind.wordBuilder => (
          tr('Word Builder', 'ቃል ገንቢ'),
          tr('Copying visible word tiles', 'የሚታዩ የቃል ፊደሎችን ማስቀመጥ'),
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
        Text(tr('No recorded answers yet.', 'እስካሁን የተመዘገበ መልስ የለም።'),
            style: const TextStyle(color: FidelColors.muted))
      else ...[
        Text(
            tr('Submitted answers: ${summary!.attempts}',
                'የተሰጡ መልሶች፦ ${summary!.attempts}'),
            style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(tr('Incorrect answers: ${summary!.incorrect}',
            'የተሳሳቱ መልሶች፦ ${summary!.incorrect}')),
        const SizedBox(height: 8),
        Text(tr('Independent correct: ${summary!.independentCorrect}',
            'ያለ እገዛ ትክክለኛ፦ ${summary!.independentCorrect}')),
        const SizedBox(height: 8),
        Text(tr('Assisted correct: ${summary!.assistedCorrect}',
            'በእገዛ ትክክለኛ፦ ${summary!.assistedCorrect}')),
        const SizedBox(height: 8),
        Text(tr('Completed rounds: ${summary!.completedSessions}',
            'የተጠናቀቁ ዙሮች፦ ${summary!.completedSessions}')),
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
