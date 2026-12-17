import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/progress/learning_report.dart';
import '../../core/storage/profile_providers.dart';

class LearningReportScreen extends ConsumerStatefulWidget {
  const LearningReportScreen({super.key, required this.profileId});
  final String profileId;
  @override
  ConsumerState<LearningReportScreen> createState() => _LearningReportScreenState();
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
    body: FutureBuilder<LearningReport>(future: report, builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: FilledButton(onPressed: () => setState(() { report = load(); }),
          child: const Text('Retry report')));
      }
      final data = snapshot.data;
      if (data == null) return const Center(child: CircularProgressIndicator());
      return ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Visual matching progress'),
        Text('Practiced: ${data.practiced} / 231'),
        LinearProgressIndicator(value: data.practiced / 231),
        const SizedBox(height: 16),
        Text('Mastery threshold reached: ${data.mastered} / 231'),
        LinearProgressIndicator(value: data.mastered / 231),
        Text('Submitted answers: ${data.attempts}'),
        Text(data.accuracy == null ? 'Accuracy: No attempts yet' :
          'Accuracy: ${(data.accuracy! * 100).round()}%'),
        const Text('Accuracy includes assisted correct answers.'),
        const SizedBox(height: 16),
        Text('Due for review: ${data.due.length}'),
        Wrap(spacing: 8, children: [for (final glyph in data.due)
          Chip(label: Text(glyph, style: const TextStyle(fontSize: 24)))]),
        const Text('Use My practice to review these letters. Matching progress does not establish reading or pronunciation proficiency.'),
      ]);
    }));
}
