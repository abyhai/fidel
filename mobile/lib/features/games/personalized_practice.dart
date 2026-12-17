import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/games/matching_game.dart';
import '../../core/progress/practice_plan.dart';
import '../../core/storage/profile_providers.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_game_driver.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/learning/learning_evidence.dart';
import 'game_evidence_status.dart';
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
  bool get controlsBusy => busy || ref.read(learningStorageBusyProvider);
  bool needsProfile = false;
  bool failed = false;
  bool storageNeedsReopen = false;
  bool boundLearnerMissing = false;
  int? boundExplorer;
  bool? correct;
  EvidenceGameDriver? _evidence;
  EvidenceGameDriver get evidence => _evidence!;
  String tr(String en, String am) => widget.amharic ? am : en;

  @override
  void initState() {
    super.initState();
    replaceEvidence();
  }

  void replaceEvidence() {
    _evidence?.removeListener(evidenceChanged);
    _evidence?.dispose();
    _evidence = ref.read(evidenceGameDriverFactoryProvider)()
      ..addListener(evidenceChanged);
  }

  void evidenceChanged() {
    if (!mounted) return;
    setState(() {
      if (evidence.requiresNewRound) {
        game = null;
        picked = null;
        correct = null;
        profileId = null;
        boundExplorer = null;
      }
    });
  }

  @override
  void dispose() {
    _evidence?.removeListener(evidenceChanged);
    _evidence?.dispose();
    super.dispose();
  }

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

  Future<void> start(
      {EvidenceGameDriver? expectedDriver,
      MatchingSession? expectedGame,
      bool requireNoGame = false}) async {
    if ((expectedDriver != null && !identical(expectedDriver, evidence)) ||
        (expectedGame != null && !identical(expectedGame, game)) ||
        (requireNoGame && game != null)) {
      return;
    }
    if (!mounted || (game != null && !game!.finished)) return;
    if (controlsBusy || (evidence.hasPending && !evidence.requiresNewRound)) {
      return;
    }
    if (storageNeedsReopen) {
      if (!ref.read(learningStorageReopenerProvider)()) return;
      storageNeedsReopen = false;
    }
    if (evidence.session != null || evidence.requiresNewRound) {
      replaceEvidence();
    }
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
      final candidate = MatchingSession(
          random: Random(),
          length: plan.length,
          choiceCount: plan.choices,
          reviewTargets: plan.due);
      await evidence.start(
        learnerId: child.id,
        activity:
            const LearningActivity(LearningActivityKind.personalizedPractice),
        plannedItemCount: plan.length,
        onCommitted: () {
          if (!mounted) return;
          setState(() {
            profileId = child.id;
            boundExplorer = profiles.indexOf(child) + 1;
            boundLearnerMissing = false;
            game = candidate;
          });
        },
      );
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

  Future<void> answer(String glyph,
      {MatchingSession? expectedGame,
      MatchingQuestion? expectedQuestion}) async {
    if (!mounted) return;
    final session = game;
    if ((expectedGame != null && !identical(session, expectedGame)) ||
        (expectedQuestion != null &&
            !identical(session?.question, expectedQuestion))) {
      return;
    }
    if (controlsBusy ||
        evidence.hasPending ||
        evidence.requiresNewRound ||
        session == null ||
        session.answered ||
        session.finished ||
        !session.question.choices.contains(glyph)) {
      return;
    }
    setState(() {
      failed = false;
      picked = glyph;
      message = '';
      correct = null;
    });
    final isCorrect = glyph == session.question.target;
    await evidence.answer(
      promptId: 'slot.${session.completed + 1}',
      target: session.question.target,
      correct: isCorrect,
      onCommitted: () {
        if (!mounted || !identical(game, session)) return;
        setState(() {
          if (evidence.session?.attempts.last.result.assistance !=
              AssistanceLevel.none) {
            session.hint();
          }
          session.answer(glyph);
          correct = isCorrect;
          message = isCorrect
              ? tr('Well done!', 'በጣም ጥሩ!')
              : tr('Try again.', 'እንደገና ሞክር።');
        });
      },
    );
  }

  Future<void> hint(
      {MatchingSession? expectedGame,
      MatchingQuestion? expectedQuestion}) async {
    if (!mounted) return;
    final current = game;
    if ((expectedGame != null && !identical(current, expectedGame)) ||
        (expectedQuestion != null &&
            !identical(current?.question, expectedQuestion))) {
      return;
    }
    if (controlsBusy ||
        evidence.hasPending ||
        current == null ||
        current.finished ||
        current.answered) {
      return;
    }
    await evidence.hint(
        promptId: 'slot.${current.completed + 1}',
        target: current.question.target,
        onCommitted: () {
          if (!mounted || !identical(current, game)) return;
          setState(() {
            current.hint();
            failed = false;
            correct = null;
            message = tr('Compare the shapes carefully.', 'የፊደሎቹን ቅርጽ አወዳድር።');
          });
        });
  }

  @override
  Widget build(BuildContext context) {
    if (evidence.checkExpiry(notify: false)) {
      game = null;
      picked = null;
      correct = null;
    }
    final session = game;
    final question = session?.question;
    final round = evidence;
    final storageBusy = ref.watch(learningStorageBusyProvider);
    final pending = evidence.hasPending || evidence.requiresNewRound;
    final snapshot = ref.watch(journeyProvider).snapshot;
    final currentPosition =
        snapshot?.profiles.indexWhere((profile) => profile.id == profileId);
    final displayedExplorer = currentPosition != null && currentPosition >= 0
        ? currentPosition + 1
        : boundExplorer;
    final missing = boundLearnerMissing ||
        (session != null &&
            snapshot != null &&
            !snapshot.profiles.any((profile) => profile.id == profileId));
    final switched =
        session != null && ref.watch(activeChildProvider) != profileId;
    final childSelected =
        ref.watch(activeChildProvider) != null && !needsProfile;
    return Scaffold(
      appBar: AppBar(title: Text(tr('My practice', 'የእኔ ልምምድ')), actions: [
        IconButton(
            tooltip: tr('Family profiles', 'የቤተሰብ መለያዎች'),
            onPressed: controlsBusy ? null : openProfiles,
            icon: const FidelIcon(FidelIconType.people,
                color: FidelColors.primary)),
      ]),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
            children: [
              if (session == null)
                GameEvidenceStatus(
                    driver: evidence,
                    amharic: widget.amharic,
                    storageBusy: storageBusy || busy),
              if (session == null)
                _introduction(context, childSelected, round)
              else ...[
                Text(
                    tr('This round: Explorer $displayedExplorer',
                        'ይህ ዙር፦ ተጫዋች $displayedExplorer'),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: FidelColors.primary)),
                if (missing || switched) ...[
                  const SizedBox(height: 10),
                  _notice(
                      missing
                          ? tr(
                              'This learner was removed. Start a new round to continue.',
                              'ይህ መለያ ተሰርዟል። ለመቀጠል አዲስ ዙር ጀምር።')
                          : tr(
                              'You changed explorers. This round still belongs to the learner who started it.',
                              'ተጫዋቹ ተቀይሯል። ይህ ዙር አሁንም ለጀመረው ተጫዋች ነው።'),
                      error: missing),
                  OutlinedButton(
                      onPressed: controlsBusy
                          ? null
                          : () {
                              if (!mounted ||
                                  controlsBusy ||
                                  !identical(round, evidence)) {
                                return;
                              }
                              replaceEvidence();
                              setState(() {
                                game = null;
                                profileId = null;
                                boundExplorer = null;
                                boundLearnerMissing = false;
                                message = '';
                              });
                              start();
                            },
                      child: Text(tr(
                          'Start a new round for the selected explorer',
                          'ለተመረጠው ተጫዋች አዲስ ዙር ጀምር'))),
                  const SizedBox(height: 14),
                ],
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
                      child: Semantics(
                          label: tr('Target letter: ${session.question.target}',
                              'የሚፈለገው ፊደል፦ ${session.question.target}'),
                          child: ExcludeSemantics(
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
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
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
                          )))),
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
                                onPressed: controlsBusy ||
                                        pending ||
                                        missing ||
                                        session.answered
                                    ? null
                                    : () => answer(glyph,
                                        expectedGame: session,
                                        expectedQuestion: question),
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
                  GameEvidenceStatus(
                      driver: evidence,
                      amharic: widget.amharic,
                      storageBusy: storageBusy || busy),
                  const SizedBox(height: 12),
                  if (session.answered)
                    FilledButton(
                        onPressed: controlsBusy || pending || missing
                            ? null
                            : () {
                                if (!mounted ||
                                    controlsBusy ||
                                    evidence.hasPending ||
                                    !identical(game, session) ||
                                    !identical(session.question, question)) {
                                  return;
                                }
                                setState(() {
                                  session.next();
                                  message = '';
                                  picked = null;
                                  correct = null;
                                  failed = false;
                                });
                              },
                        child: Text(tr('Next', 'ቀጣይ')))
                  else
                    Center(
                        child: TextButton.icon(
                            icon: const FidelIcon(FidelIconType.spark,
                                size: 18, color: FidelColors.primary),
                            onPressed: controlsBusy ||
                                    pending ||
                                    missing ||
                                    (evidence.session?.prompt?.id ==
                                            'slot.${session.completed + 1}' &&
                                        evidence.session?.prompt?.hintUsed ==
                                            true)
                                ? null
                                : () => hint(
                                    expectedGame: session,
                                    expectedQuestion: question),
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

  Widget _introduction(
          BuildContext context, bool childSelected, EvidenceGameDriver round) =>
      Column(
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
                onPressed: controlsBusy ? null : openProfiles,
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
              onPressed: controlsBusy || evidence.hasPending || !childSelected
                  ? null
                  : () => start(expectedDriver: round, requireNoGame: true),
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
                  onPressed:
                      controlsBusy ? null : () => start(expectedGame: session),
                  child: Text(tr('Practice again', 'እንደገና ተለማመድ')))),
          if (failed && message.isNotEmpty) ...[
            const SizedBox(height: 14),
            _notice(message, error: true),
          ],
        ]),
      );
}
