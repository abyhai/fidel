import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/games/matching_game.dart';
import '../../core/progress/practice_plan.dart';
import '../../core/storage/profile_providers.dart';
import '../profiles/profile_screen.dart';

class PersonalizedPractice extends ConsumerStatefulWidget {
  const PersonalizedPractice({super.key});
  @override
  ConsumerState<PersonalizedPractice> createState() => _PersonalizedPracticeState();
}

class _PersonalizedPracticeState extends ConsumerState<PersonalizedPractice> {
  MatchingSession? game;
  String? profileId;
  String message = '';
  bool busy = false;

  Future<void> start() async {
    if (busy) return;
    setState(() { busy = true; message = ''; });
    try {
      final id = ref.read(activeChildProvider);
      final repo = await ref.read(profileRepositoryProvider.future);
      final profiles = await repo.load();
      final child = profiles.where((p) => p.id == id).firstOrNull;
      if (!mounted) return;
      if (child == null) {
        setState(() => message = 'Select a child in Family profiles first.');
        return;
      }
      final due = await repo.dueGlyphs(child.id, DateTime.now());
      if (!mounted) return;
      final plan = PracticePlan(child.ageBand, due);
      setState(() {
        profileId = child.id;
        game = MatchingSession(random: Random(), length: plan.length,
          choiceCount: plan.choices, reviewTargets: plan.due);
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Unable to load practice. Please retry.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> answer(String glyph) async {
    final session = game;
    if (busy || session == null || session.answered || session.finished) return;
    setState(() => busy = true);
    try {
      final repo = await ref.read(profileRepositoryProvider.future);
      final correct = glyph == session.question.target;
      await repo.recordAttempt(profileId!, session.question.target,
        correctAnswer: correct, assisted: session.assisted, now: DateTime.now());
      if (!mounted) return;
      setState(() {
        session.answer(glyph);
        message = correct ? 'Well done!' : 'Try again.';
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Progress could not be saved. Please retry.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = game;
    return Scaffold(appBar: AppBar(title: const Text('My practice')),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        if (session == null)
          FilledButton(onPressed: busy ? null : start, child: const Text('Start personalized practice'))
        else ...[
          LinearProgressIndicator(value: session.completed / session.length),
          Text('${session.completed} / ${session.length}'),
          if (session.finished) ...[
            Text('Independent matches: ${session.independentCorrect}'),
            FilledButton(onPressed: busy ? null : start, child: const Text('Practice again')),
          ] else ...[
            Center(child: Text(session.question.target, style: const TextStyle(fontSize: 72))),
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final glyph in session.question.choices)
                OutlinedButton(onPressed: busy || session.answered ? null : () => answer(glyph),
                  child: Text(glyph, style: const TextStyle(fontSize: 36))),
            ]),
            TextButton(onPressed: busy || session.answered ? null : () => setState(() {
              session.hint(); message = 'Compare the shapes carefully.';
            }), child: const Text('Hint')),
            if (session.answered) FilledButton(onPressed: busy ? null : () => setState(() {
              session.next(); message = '';
            }), child: const Text('Next')),
          ],
        ],
        if (busy) const LinearProgressIndicator(),
        Text(message),
      ])));
  }
}
