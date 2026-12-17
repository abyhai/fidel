import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/games/matching_game.dart';
import '../../core/progress/practice_plan.dart';
import '../../core/storage/profile_providers.dart';
import '../profiles/profile_screen.dart';

class PersonalizedPractice extends ConsumerStatefulWidget {
  const PersonalizedPractice({super.key, this.amharic = false});
  final bool amharic;

  @override
  ConsumerState<PersonalizedPractice> createState() =>
      _PersonalizedPracticeState();
}

class _PersonalizedPracticeState extends ConsumerState<PersonalizedPractice> {
  MatchingSession? game;
  String? profileId;
  String? picked;
  String message = '';
  bool busy = false;
  bool needsProfile = false;
  bool failed = false;
  bool storageNeedsReopen = false;
  bool? correct;
  String tr(String en, String am) => widget.amharic ? am : en;

  Future<void> openProfiles() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
    if (!mounted) return;
    setState(() {
      needsProfile = ref.read(activeChildProvider) == null;
      message = '';
      failed = false;
    });
  }

  Future<void> start() async {
    if (busy) return;
    reopenStorageIfNeeded();
    setState(() {
      busy = true;
      message = '';
      failed = false;
      needsProfile = false;
      correct = null;
      picked = null;
    });
    try {
      final id = ref.read(activeChildProvider);
      final repo = await ref.read(profileRepositoryProvider.future);
      final profiles = await repo.load();
      final child = profiles.where((p) => p.id == id).firstOrNull;
      if (!mounted) return;
      if (child == null) {
        setState(() {
          needsProfile = true;
          message = tr(
              'Select a child in Family profiles first.', 'መጀመሪያ የልጅ መለያ ምረጥ።');
        });
        return;
      }
      final due = await repo.dueGlyphs(child.id, DateTime.now());
      if (!mounted) return;
      final plan = PracticePlan(child.ageBand, due);
      setState(() {
        profileId = child.id;
        game = MatchingSession(
            random: Random(),
            length: plan.length,
            choiceCount: plan.choices,
            reviewTargets: plan.due);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          storageNeedsReopen = true;
          message = tr('Unable to load practice. Please retry.',
              'ልምምዱን መክፈት አልተቻለም። እንደገና ሞክር።');
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> answer(String glyph) async {
    final session = game;
    if (busy || session == null || session.answered || session.finished) return;
    reopenStorageIfNeeded();
    setState(() {
      busy = true;
      failed = false;
      picked = glyph;
      message = '';
      correct = null;
    });
    try {
      final repo = await ref.read(profileRepositoryProvider.future);
      final isCorrect = glyph == session.question.target;
      await repo.recordAttempt(profileId!, session.question.target,
          correctAnswer: isCorrect,
          assisted: session.assisted,
          now: DateTime.now());
      if (!mounted) return;
      setState(() {
        session.answer(glyph);
        correct = isCorrect;
        message = isCorrect
            ? tr('Well done!', 'በጣም ጥሩ!')
            : tr('Try again.', 'እንደገና ሞክር።');
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          storageNeedsReopen = true;
          message = tr('Progress could not be saved. Please retry.',
              'እድገቱን ማስቀመጥ አልተቻለም። እንደገና ሞክር።');
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void reopenStorageIfNeeded() {
    if (storageNeedsReopen) {
      ref.invalidate(profileRepositoryProvider);
      storageNeedsReopen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = game;
    final childSelected =
        ref.watch(activeChildProvider) != null && !needsProfile;
    return Scaffold(
      appBar: AppBar(title: Text(tr('My practice', 'የእኔ ልምምድ'))),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
            children: [
              if (session == null)
                _introduction(context, childSelected)
              else ...[
                Text(tr('A LITTLE REVIEW, JUST FOR YOU', 'የእኔ ልምምድ'),
                    style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800,
                        color: FidelColors.primary)),
                const SizedBox(height: 12),
                Text(tr('One little discovery at a time.', 'በራስህ ፍጥነት ተማር።'),
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 20),
                Semantics(
                    label: tr(
                        '${session.completed} of ${session.length} matches complete',
                        '${session.completed} / ${session.length}'),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                            value: session.completed / session.length,
                            color: FidelColors.primary,
                            backgroundColor: FidelColors.border,
                            minHeight: 7))),
                const SizedBox(height: 8),
                Text('${session.completed} / ${session.length}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: FidelColors.muted)),
                const SizedBox(height: 24),
                if (session.finished)
                  _completion(context, session)
                else ...[
                  Text(tr('Find this letter', 'ይህን ፊደል ፈልግ'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 18),
                  Center(
                      child: Container(
                    width: 180,
                    height: 180,
                    padding: const EdgeInsets.all(20),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: FidelColors.sky,
                        borderRadius: BorderRadius.circular(48),
                        border: Border.all(color: FidelColors.coral)),
                    child: AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        child: FittedBox(
                            key: ValueKey(session.question),
                            fit: BoxFit.scaleDown,
                            child: Text(session.question.target,
                                style: const TextStyle(
                                    fontSize: 92,
                                    height: 1.4,
                                    color: FidelColors.primary)))),
                  )),
                  const SizedBox(height: 28),
                  Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final glyph in session.question.choices)
                          SizedBox(
                              width: 92,
                              height: 94,
                              child: OutlinedButton(
                                onPressed: busy || session.answered
                                    ? null
                                    : () => answer(glyph),
                                style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.all(12),
                                    disabledForegroundColor:
                                        FidelColors.primary,
                                    backgroundColor: picked == glyph
                                        ? (correct == true
                                            ? FidelColors.mint
                                            : FidelColors.peach)
                                        : FidelColors.lavender,
                                    side: BorderSide(
                                        color: picked == glyph
                                            ? FidelColors.primary
                                            : FidelColors.border,
                                        width: picked == glyph ? 2 : 1),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(24))),
                                child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(glyph,
                                        style: const TextStyle(fontSize: 40))),
                              )),
                      ]),
                  const SizedBox(height: 18),
                  if (message.isNotEmpty)
                    _notice(message, error: failed || correct == false),
                  const SizedBox(height: 12),
                  if (session.answered)
                    FilledButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                  session.next();
                                  message = '';
                                  picked = null;
                                  correct = null;
                                  failed = false;
                                }),
                        child: Text(tr('Next', 'ቀጣይ')))
                  else
                    Center(
                        child: TextButton.icon(
                            icon: const FidelIcon(FidelIconType.spark,
                                size: 18, color: FidelColors.primary),
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                      session.hint();
                                      failed = false;
                                      correct = null;
                                      message = tr(
                                          'Compare the shapes carefully.',
                                          'የፊደሎቹን ቅርጽ አወዳድር።');
                                    }),
                            label: Text(tr('Hint', 'ፍንጭ')))),
                ],
              ],
              if (busy)
                Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Semantics(
                        liveRegion: true,
                        label: tr(
                            'Getting your practice ready', 'ልምምዱን በማዘጋጀት ላይ'),
                        child: const Center(
                            child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2))))),
            ]),
      ))),
    );
  }

  Widget _introduction(BuildContext context, bool childSelected) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                  color: FidelColors.paper,
                  border: Border.all(color: FidelColors.border),
                  borderRadius: BorderRadius.circular(28)),
              child: Column(children: [
                Container(
                    padding: const EdgeInsets.all(24),
                    decoration: const BoxDecoration(
                        color: FidelColors.mint, shape: BoxShape.circle),
                    child: const FidelIcon(FidelIconType.leaf,
                        size: 48, color: FidelColors.primary)),
                const SizedBox(height: 24),
                Text(tr('Small steps. Lasting roots.', 'በራስህ ፍጥነት ተማር።'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 12),
                Text(
                    tr('A calm matching session, shaped around your child’s age and letters ready to revisit.',
                        'ለልጅዎ ዕድሜ የሚስማማ የፊደል ልምምድ።'),
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: FidelColors.muted, height: 1.6)),
                const SizedBox(height: 24),
                _detail(FidelIconType.spark,
                    tr('A challenge for their age', 'ለዕድሜው የሚስማማ ልምምድ')),
                const SizedBox(height: 14),
                _detail(FidelIconType.leaf,
                    tr('Familiar letters to revisit', 'የፊደል ክለሳ')),
                const SizedBox(height: 14),
                _detail(FidelIconType.lock,
                    tr('Progress saved on this device', 'እድገት በዚህ መሣሪያ ይቀመጣል')),
              ])),
          const SizedBox(height: 20),
          if (!childSelected) ...[
            _notice(tr('Select a child in Family profiles first.',
                'መጀመሪያ የልጅ መለያ ምረጥ።')),
            const SizedBox(height: 12),
            OutlinedButton.icon(
                onPressed: busy ? null : openProfiles,
                icon: const FidelIcon(FidelIconType.people,
                    size: 21, color: FidelColors.primary),
                label: Text(tr('Open Family profiles', 'የልጅ መለያዎች'))),
            const SizedBox(height: 12),
          ],
          if (message.isNotEmpty && !needsProfile) ...[
            _notice(message, error: failed),
            const SizedBox(height: 12),
          ],
          FilledButton(
              onPressed: busy || !childSelected ? null : start,
              child: Text(tr('Start personalized practice', 'የእኔን ልምምድ ጀምር'),
                  textAlign: TextAlign.center)),
        ],
      );

  Widget _detail(FidelIconType icon, String text) => Row(children: [
        FidelIcon(icon, size: 20, color: FidelColors.primary),
        const SizedBox(width: 12),
        Expanded(
            child: Text(text,
                style:
                    const TextStyle(fontSize: 13, color: FidelColors.primary))),
      ]);

  Widget _notice(String text, {bool error = false}) => Semantics(
      liveRegion: true,
      child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: error ? FidelColors.peach : FidelColors.mint,
              borderRadius: BorderRadius.circular(18)),
          child: Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: FidelColors.primary))));

  Widget _completion(BuildContext context, MatchingSession session) =>
      Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
            color: FidelColors.paper,
            border: Border.all(color: FidelColors.border),
            borderRadius: BorderRadius.circular(28)),
        child: Column(children: [
          Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                  color: FidelColors.gold, shape: BoxShape.circle),
              child: const FidelIcon(FidelIconType.sun,
                  size: 48, color: FidelColors.primary)),
          const SizedBox(height: 20),
          Semantics(
              liveRegion: true,
              child: Text(tr('Practice complete!', 'ተጠናቋል!'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium)),
          const SizedBox(height: 10),
          Text(tr('A little more confident, one letter at a time.', 'በጣም ጥሩ!'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: FidelColors.muted)),
          const SizedBox(height: 20),
          Text(
              tr('Independent matches: ${session.independentCorrect}',
                  'ያለ እገዛ: ${session.independentCorrect}'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: FidelColors.primary)),
          const SizedBox(height: 24),
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: busy ? null : start,
                  child: Text(tr('Practice again', 'እንደገና ተለማመድ')))),
          if (failed && message.isNotEmpty) ...[
            const SizedBox(height: 14),
            _notice(message, error: true),
          ],
        ]),
      );
}
