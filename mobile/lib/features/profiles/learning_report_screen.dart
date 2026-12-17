import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/progress/learning_report.dart';
import '../../core/storage/profile_providers.dart';

class LearningReportScreen extends ConsumerStatefulWidget {
  const LearningReportScreen({super.key, required this.profileId});
  final String profileId;
  @override
  ConsumerState<LearningReportScreen> createState() =>
      _LearningReportScreenState();
}

class _LearningReportScreenState extends ConsumerState<LearningReportScreen> {
  late Future<LearningReport> report = load();
  Future<LearningReport> load() async {
    final repo = await ref.read(profileRepositoryProvider.future);
    return repo.learningReport(widget.profileId, DateTime.now());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Learning report')),
        body: FutureBuilder<LearningReport>(
          future: report,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                  child: FilledButton(
                      onPressed: () => setState(() {
                            ref.invalidate(profileRepositoryProvider);
                            report = load();
                          }),
                      child: const Text('Retry report')));
            }
            final data = snapshot.data;
            if (data == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
              children: [
                Center(
                    child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('ONE LITTLE STEP AT A TIME',
                            style: TextStyle(
                                color: FidelColors.primary,
                                fontSize: 11,
                                letterSpacing: 1.7,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        Text('Watch their confidence grow.',
                            style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 10),
                        const Text('Visual matching progress',
                            style: TextStyle(color: FidelColors.muted)),
                        const SizedBox(height: 26),
                        LayoutBuilder(builder: (context, constraints) {
                          final width = constraints.maxWidth >= 560
                              ? (constraints.maxWidth - 16) / 2
                              : constraints.maxWidth;
                          return Wrap(spacing: 16, runSpacing: 16, children: [
                            SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: FidelIconType.leaf,
                                  value: '${data.practiced}',
                                  label: 'Practiced: ${data.practiced} / 231',
                                  description:
                                      'Letters explored through matching practice',
                                  progress: data.practiced / 231,
                                  color: FidelColors.mint,
                                )),
                            SizedBox(
                                width: width,
                                child: _MetricCard(
                                  icon: FidelIconType.spark,
                                  value: '${data.mastered}',
                                  label:
                                      'Mastery threshold reached: ${data.mastered} / 231',
                                  description:
                                      'Three consecutive independent matches',
                                  progress: data.mastered / 231,
                                  color: FidelColors.peach,
                                )),
                          ]);
                        }),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                              color: FidelColors.paper,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: FidelColors.border)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('A closer look',
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                const SizedBox(height: 16),
                                Text('Submitted answers: ${data.attempts}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 10),
                                Text(
                                    data.accuracy == null
                                        ? 'Accuracy: No attempts yet'
                                        : 'Accuracy: ${(data.accuracy! * 100).round()}%',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 8),
                                const Text(
                                    'Accuracy includes assisted correct answers.',
                                    style: TextStyle(
                                        color: FidelColors.muted,
                                        fontSize: 13)),
                              ]),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                              color: FidelColors.mint,
                              borderRadius: BorderRadius.circular(24)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  const FidelIcon(FidelIconType.sun,
                                      size: 26, color: FidelColors.primary),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Text(
                                          'Due for review: ${data.due.length}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  color: FidelColors.primary))),
                                ]),
                                const SizedBox(height: 14),
                                if (data.due.isEmpty)
                                  Text(
                                      data.attempts == 0
                                          ? 'Their first little adventure is still ahead.'
                                          : 'No letters are due right now. A lovely moment to explore something new.',
                                      style: const TextStyle(
                                          color: FidelColors.primary))
                                else
                                  Wrap(spacing: 8, runSpacing: 8, children: [
                                    for (final glyph in data.due)
                                      Container(
                                          constraints: const BoxConstraints(
                                              minWidth: 50, minHeight: 50),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                              color: FidelColors.paper,
                                              borderRadius:
                                                  BorderRadius.circular(14)),
                                          child: Text(glyph,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                  fontSize: 26,
                                                  color: FidelColors.primary))),
                                  ]),
                              ]),
                        ),
                        const SizedBox(height: 22),
                        const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FidelIcon(FidelIconType.heart,
                                  size: 19, color: FidelColors.muted),
                              SizedBox(width: 10),
                              Expanded(
                                  child: Text(
                                      'Use My practice to review these letters. Matching progress does not establish reading or pronunciation proficiency.',
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: FidelColors.muted,
                                          height: 1.6))),
                            ]),
                      ]),
                )),
              ],
            );
          },
        ),
      );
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
