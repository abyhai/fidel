import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/games/framework/game_configuration.dart';
import '../../core/games/framework/game_round.dart';
import '../../core/storage/profile_providers.dart';
import '../../core/progress/adaptive_plan.dart';
import '../../core/progress/adaptive_policy.dart';
import '../../core/progress/matching_recommendations.dart';
import '../../core/learning/learning_evidence_repository.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_game_driver.dart';
import '../../core/learning/evidence_providers.dart';
import 'game_evidence_status.dart';
import 'game_lifecycle_controls.dart';
import 'learner_switch_providers.dart';
import 'matching_framework_providers.dart';
import '../profiles/profile_screen.dart';

class PersonalizedPractice extends ConsumerStatefulWidget {
  const PersonalizedPractice({super.key, this.amharic = false});
  final bool amharic;
  @override
  ConsumerState<PersonalizedPractice> createState() =>
      _PersonalizedPracticeState();
}

class _PersonalizedPracticeState extends ConsumerState<PersonalizedPractice> {
  late final GameLifecycleBridge lifecycle;
  final Object switchOwner = Object();
  void Function()? unregisterSwitch;
  String? launchLearnerId;
  GameRound? game;
  GamePrompt? answeredPrompt;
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
  int? removedLength, removedChoices;
  int launchChoices = 0;
  Set<String> suggestedHints = {};
  bool? correct;
  EvidenceGameDriver? _evidence;
  EvidenceGameDriver get evidence => _evidence!;
  String tr(String en, String am) => widget.amharic ? am : en;

  @override
  void initState() {
    super.initState();
    lifecycle = GameLifecycleBridge(
        driver: () => evidence,
        round: () => game,
        storageBusy: () => controlsBusy,
        mounted: () => mounted,
        active: () => gameViewIsActive(context),
        refresh: () {
          if (mounted) setState(() {});
        },
        reject: _rejectAcknowledgement,
        switchOwnerIdentity: switchOwner);
    replaceEvidence();
    unregisterSwitch = ref.read(learnerSwitchCoordinatorProvider).register(
        GameLearnerSwitchParticipant(
            ownerIdentity: switchOwner,
            driver: () => evidence,
            round: () => game,
            launchLearnerId: () => launchLearnerId,
            busy: () => controlsBusy,
            bridge: lifecycle,
            reset: resetAfterLearnerSwitch));
  }

  void replaceEvidence() {
    _evidence?.removeListener(evidenceChanged);
    _evidence?.dispose();
    _evidence = ref.read(evidenceGameDriverFactoryProvider)()
      ..addListener(evidenceChanged);
  }

  void _clearDetails() {
    lifecycle.clear();
    launchLearnerId = null;
    game?.invalidate();
    game = null;
    answeredPrompt = null;
    picked = null;
    correct = null;
    profileId = null;
    boundExplorer = null;
    launchChoices = 0;
    suggestedHints = {};
    message = '';
    if (!boundLearnerMissing) {
      removedLength = null;
      removedChoices = null;
    }
  }

  void evidenceChanged() {
    if (!mounted) return;
    setState(() {
      if (evidence.requiresNewRound) _clearDetails();
    });
  }

  void _removeBoundView() {
    if (game == null) return;
    removedLength = game!.plannedItemCount;
    removedChoices = launchChoices;
    boundLearnerMissing = true;
    _clearDetails();
  }

  void _rejectAcknowledgement(GameRound candidate) {
    candidate.invalidate();
    if (!mounted) return;
    replaceEvidence();
    setState(() {
      _clearDetails();
      failed = false;
      storageNeedsReopen = false;
      message =
          tr('This round ended. Start a new round.', 'ይህ ዙር አልቋል። አዲስ ዙር ጀምር።');
    });
  }

  @override
  void dispose() {
    unregisterSwitch?.call();
    lifecycle.clear();
    launchLearnerId = null;
    game?.invalidate();
    answeredPrompt = null;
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
      GameRound? expectedGame,
      bool requireNoGame = false,
      GameViewStamp? expectedView}) async {
    if (expectedView != null && !lifecycle.accepts(expectedView)) return;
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
      _clearDetails();
      replaceEvidence();
    }
    setState(() {
      boundLearnerMissing = false;
      removedLength = null;
      removedChoices = null;
      busy = true;
      message = '';
      failed = false;
      needsProfile = false;
      correct = null;
      picked = null;
    });
    final preparing = evidence;
    try {
      final id = ref.read(activeChildProvider);
      launchLearnerId = id;
      final repo = await ref.read(profileRepositoryProvider.future);
      final profiles = await repo.load();
      final child = profiles.where((profile) => profile.id == id).firstOrNull;
      if (!mounted ||
          !identical(evidence, preparing) ||
          launchLearnerId != id) {
        return;
      }
      if (child == null) {
        setState(() {
          needsProfile = true;
          message = tr(
              'Select a child in Family profiles first.', 'መጀመሪያ የልጅ መለያ ምረጥ።');
        });
        return;
      }
      if (repo is! LearningEvidenceRepository) {
        throw StateError('Adaptive progress is unavailable');
      }
      final summary =
          await (repo as LearningEvidenceRepository).evidenceSummary(child.id);
      final plan = matchingRecommendations(
          summary, child.ageBand, ref.read(journeyClockProvider)());
      final legacyDue =
          await repo.dueGlyphs(child.id, ref.read(journeyClockProvider)());
      if (!mounted ||
          !identical(evidence, preparing) ||
          launchLearnerId != id) {
        return;
      }
      final configuration = MatchingConfiguration(
          ageBand: child.ageBand,
          confusionChoices: bundledAdaptivePolicy.activeConfusions,
          length:
              plan.recommendations.isEmpty ? null : plan.recommendations.length,
          reviewTargets: summary.progress.isEmpty && legacyDue.isNotEmpty
              ? legacyDue.map(gameGlyphReference)
              : plan.recommendations.map((r) => r.target.item));
      suggestedHints = plan.recommendations
          .where((r) => r.support == AdaptiveSupport.offerHint)
          .map((r) => resolveGameGlyph(r.target.item).glyph)
          .toSet();
      final candidate = ref.read(matchingRoundFactoryProvider)(
          'personalized-practice', configuration);
      final writing = evidence;
      await writing.start(
          learnerId: child.id,
          activity: candidate.activity,
          plannedItemCount: candidate.plannedItemCount,
          onCommitted: () {
            if (!mounted || !identical(evidence, writing)) {
              candidate.invalidate();
              return;
            }
            try {
              final committed = writing.session;
              if (committed == null || writing.requiresNewRound) {
                throw StateError('The round ended before acknowledgement');
              }
              candidate.bind(committed);
              setState(() {
                profileId = child.id;
                boundExplorer = profiles.indexOf(child) + 1;
                boundLearnerMissing = false;
                game = candidate;
                answeredPrompt = null;
                launchChoices = configuration.choices;
              });
            } on StateError {
              _rejectAcknowledgement(candidate);
            }
          });
    } catch (_) {
      if (mounted && identical(evidence, preparing)) {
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

  Future<void> answer(String choiceId,
      {GameRound? expectedGame,
      GamePrompt? expectedQuestion,
      required GameViewStamp expectedView}) async {
    if (!lifecycle.accepts(expectedView)) return;
    if (!mounted) return;
    final current = game;
    final prompt = expectedQuestion ?? current?.currentPrompt;
    if (controlsBusy ||
        lifecycle.blocked ||
        evidence.hasPending ||
        evidence.requiresNewRound ||
        current == null ||
        prompt == null ||
        (expectedGame != null && !identical(current, expectedGame))) {
      return;
    }
    final evaluated = current.evaluate(choiceId, prompt: prompt);
    if (evaluated == null) return;
    setState(() {
      failed = false;
      picked = evaluated.choice.glyph;
      message = '';
      correct = null;
    });
    final writing = evidence;
    await writing.answer(
        promptId: prompt.id,
        target: prompt.targetGlyph,
        correct: evaluated.correct,
        onCommitted: () {
          if (!mounted ||
              !identical(game, current) ||
              !identical(evidence, writing)) {
            current.invalidate();
            return;
          }
          try {
            final committed = writing.session;
            if (committed == null || writing.requiresNewRound) {
              throw StateError('The round ended before acknowledgement');
            }
            current.acknowledgeAnswer(evaluated, committed: committed);
            setState(() {
              answeredPrompt = current.awaitingAdvance ? prompt : null;
              correct = evaluated.correct;
              message = evaluated.correct
                  ? tr('Well done!', 'በጣም ጥሩ!')
                  : tr('Try again.', 'እንደገና ሞክር።');
            });
          } on StateError {
            _rejectAcknowledgement(current);
          }
        });
  }

  Future<void> hint(
      {GameRound? expectedGame,
      GamePrompt? expectedQuestion,
      required GameViewStamp expectedView}) async {
    if (!lifecycle.accepts(expectedView)) return;
    if (!mounted) return;
    final current = game;
    final prompt = expectedQuestion ?? current?.currentPrompt;
    if (controlsBusy ||
        lifecycle.blocked ||
        evidence.hasPending ||
        evidence.requiresNewRound ||
        current == null ||
        prompt == null ||
        !current.supportsHint ||
        !identical(current.currentPrompt, prompt) ||
        (expectedGame != null && !identical(current, expectedGame))) {
      return;
    }
    final writing = evidence;
    await writing.hint(
        promptId: prompt.id,
        target: prompt.targetGlyph,
        onCommitted: () {
          if (!mounted ||
              !identical(current, game) ||
              !identical(evidence, writing)) {
            current.invalidate();
            return;
          }
          try {
            final committed = writing.session;
            if (committed == null || writing.requiresNewRound) {
              throw StateError('The round ended before acknowledgement');
            }
            current.acknowledgeHint(prompt, committed: committed);
            setState(() {
              answeredPrompt = null;
              failed = false;
              correct = null;
              message =
                  tr('Compare the shapes carefully.', 'የፊደሎቹን ቅርጽ አወዳድር።');
            });
          } on StateError {
            _rejectAcknowledgement(current);
          }
        });
  }

  void _returnToIntroduction() {
    if (!mounted) return;
    setState(() {
      boundLearnerMissing = false;
      _clearDetails();
      replaceEvidence();
      removedLength = null;
      removedChoices = null;
      failed = false;
      storageNeedsReopen = false;
      needsProfile = false;
    });
  }

  bool resetAfterLearnerSwitch(Object expectedDriver) {
    if (!mounted ||
        !identical(evidence, expectedDriver) ||
        controlsBusy ||
        evidence.busy ||
        evidence.hasPending) {
      return false;
    }
    _returnToIntroduction();
    return true;
  }

  void requestRestart(GameViewStamp stamp) {
    lifecycle.retire(stamp,
        onRetired: _returnToIntroduction,
        confirm: () => confirmGameRetirement(context,
            amharic: widget.amharic, restarting: true));
  }

  void requestLeave(GameViewStamp stamp) {
    final exiting = evidence;
    lifecycle.retire(stamp,
        onRetired: () {
          if (!mounted) return;
          setState(_clearDetails);
          popRetiredGameRoute(context, lifecycle, exiting);
        },
        confirm: () => confirmGameRetirement(context, amharic: widget.amharic));
  }

  void requestSelectedExplorer(GameViewStamp stamp) {
    final selected = ref.read(activeChildProvider);
    lifecycle.retire(stamp,
        onRetired: () {
          _returnToIntroduction();
          if (mounted &&
              selected != null &&
              ModalRoute.of(context)?.isCurrent == true &&
              ref.read(activeChildProvider) == selected) {
            start(
                expectedDriver: evidence,
                requireNoGame: true,
                expectedView: lifecycle.stamp());
          }
        },
        confirm: () => confirmGameRetirement(context,
            amharic: widget.amharic, restarting: true));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(journeyProvider.select((state) => state.snapshot),
        (_, snapshot) {
      final id = profileId ?? launchLearnerId;
      if (id != null &&
          snapshot != null &&
          !snapshot.profiles.any((profile) => profile.id == id)) {
        if (evidence.learnerId == null) {
          _clearDetails();
          replaceEvidence();
        } else {
          _removeBoundView();
          evidence.reconcile();
        }
      }
    });
    final snapshot = ref.watch(journeyProvider).snapshot;
    if (profileId != null &&
        snapshot != null &&
        !snapshot.profiles.any((profile) => profile.id == profileId)) {
      _removeBoundView();
    }
    if (evidence.checkExpiry(notify: false) ||
        evidence.requiresNewRound ||
        game?.invalidated == true) {
      _clearDetails();
    }
    final current = game;
    final displayed = current?.currentPrompt ?? answeredPrompt;
    if (current?.invalidated == true) {
      _clearDetails();
    }
    final session = game;
    final question = session == null ? null : displayed;
    final round = evidence;
    final storageBusy = ref.watch(learningStorageBusyProvider);
    final pending = evidence.hasPending || evidence.requiresNewRound;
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
    final view = lifecycle.stamp();
    return GameRouteExitGuard(
        bridge: lifecycle,
        rootTab: false,
        onExit: requestLeave,
        child: Scaffold(
          appBar: AppBar(
              leading: BackButton(onPressed: () => requestLeave(view)),
              title: Text(tr('My practice', 'የእኔ ልምምድ')),
              actions: [
                IconButton(
                    tooltip: tr('Family profiles', 'የቤተሰብ መለያዎች'),
                    onPressed: controlsBusy
                        ? null
                        : () {
                            if (lifecycle.accepts(view)) openProfiles();
                          },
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
                  if (boundLearnerMissing && removedLength != null) ...[
                    _notice(
                        tr('This learner was removed. Start a new round to continue.',
                            'ይህ መለያ ተሰርዟል። ለመቀጠል አዲስ ዙር ጀምር።'),
                        error: true),
                    const SizedBox(height: 12),
                    _removedShell(),
                    const SizedBox(height: 20),
                  ],
                  if (session == null)
                    GameEvidenceStatus(
                        driver: evidence,
                        onRetry: () => lifecycle.retry(view),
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
                          onPressed: controlsBusy || evidence.hasPending
                              ? null
                              : () => requestSelectedExplorer(view),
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
                    Text(
                        tr('One little discovery at a time.', 'በራስህ ፍጥነት ተማር።'),
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 20),
                    Semantics(
                        label: tr(
                            '${session.completedItemCount} of ${session.plannedItemCount} matches complete',
                            '${session.completedItemCount} / ${session.plannedItemCount}'),
                        child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                                value: session.completedItemCount /
                                    session.plannedItemCount,
                                color: FidelColors.primary,
                                backgroundColor: FidelColors.border,
                                minHeight: 7))),
                    const SizedBox(height: 8),
                    Text(
                        '${session.completedItemCount} / ${session.plannedItemCount}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: FidelColors.muted)),
                    const SizedBox(height: 24),
                    if (!session.finished)
                      GameLifecycleControls(
                          bridge: lifecycle,
                          amharic: widget.amharic,
                          onRestart: requestRestart,
                          onLeave: requestLeave),
                    if (session.finished)
                      _completion(context, session)
                    else if (question != null && !lifecycle.showPausePanel) ...[
                      Text(tr('Find this letter', 'ይህን ፊደል ፈልግ'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 18),
                      if (suggestedHints.contains(question.targetGlyph) &&
                          !session.awaitingAdvance)
                        Text(
                            tr('You can use a hint whenever you like.',
                                'በፈለግህ ጊዜ ፍንጭ መጠቀም ትችላለህ።'),
                            textAlign: TextAlign.center),
                      Center(
                          child: Semantics(
                              label: tr(
                                  'Target letter: ${question.targetGlyph}',
                                  'የሚፈለገው ፊደል፦ ${question.targetGlyph}'),
                              child: ExcludeSemantics(
                                  child: Container(
                                width: 180,
                                height: 180,
                                padding: const EdgeInsets.all(20),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                    color: FidelColors.sky,
                                    borderRadius: BorderRadius.circular(48),
                                    border:
                                        Border.all(color: FidelColors.coral)),
                                child: AnimatedSwitcher(
                                    duration:
                                        MediaQuery.disableAnimationsOf(context)
                                            ? Duration.zero
                                            : const Duration(milliseconds: 180),
                                    child: FittedBox(
                                        key: ValueKey(question.id),
                                        fit: BoxFit.scaleDown,
                                        child: Text(question.targetGlyph,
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
                          children: question.choices.map((choice) {
                            final glyph = choice.glyph;
                            return SizedBox(
                                width: 92,
                                height: 94,
                                child: OutlinedButton(
                                  onPressed: controlsBusy ||
                                          pending ||
                                          missing ||
                                          session.awaitingAdvance ||
                                          !choice.enabled
                                      ? null
                                      : () => answer(choice.id,
                                          expectedGame: session,
                                          expectedQuestion: question,
                                          expectedView: view),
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
                                          style:
                                              const TextStyle(fontSize: 40))),
                                ));
                          }).toList()),
                      const SizedBox(height: 18),
                      if (message.isNotEmpty)
                        _notice(message, error: failed || correct == false),
                      GameEvidenceStatus(
                          driver: evidence,
                          onRetry: () => lifecycle.retry(view),
                          amharic: widget.amharic,
                          storageBusy: storageBusy || busy),
                      const SizedBox(height: 12),
                      if (session.awaitingAdvance)
                        FilledButton(
                            onPressed: controlsBusy || pending || missing
                                ? null
                                : () {
                                    if (!mounted ||
                                        !lifecycle.accepts(view) ||
                                        lifecycle.blocked ||
                                        controlsBusy ||
                                        evidence.hasPending ||
                                        !identical(game, session) ||
                                        !identical(answeredPrompt, question)) {
                                      return;
                                    }
                                    setState(() {
                                      session.advance();
                                      answeredPrompt = null;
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
                                                question.id &&
                                            evidence.session?.prompt
                                                    ?.hintUsed ==
                                                true)
                                    ? null
                                    : () => hint(
                                        expectedGame: session,
                                        expectedQuestion: question,
                                        expectedView: view),
                                label: Text(tr('Hint', 'ፍንጭ')))),
                    ],
                  ],
                  if (busy)
                    Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: Semantics(
                            liveRegion: true,
                            label: tr('Getting your practice ready',
                                'ልምምዱን በማዘጋጀት ላይ'),
                            child: const Center(
                                child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))))),
                ]),
          ))),
        ));
  }

  Widget _introduction(
      BuildContext context, bool childSelected, EvidenceGameDriver round) {
    final view = lifecycle.stamp();
    return Column(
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
              onPressed: controlsBusy
                  ? null
                  : () {
                      if (lifecycle.accepts(view)) openProfiles();
                    },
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
                : () => start(
                    expectedDriver: round,
                    requireNoGame: true,
                    expectedView: view),
            child: Text(tr('Start personalized practice', 'የእኔን ልምምድ ጀምር'),
                textAlign: TextAlign.center)),
      ],
    );
  }

  Widget _detail(FidelIconType icon, String text) => Row(children: [
        FidelIcon(icon, size: 20, color: FidelColors.primary),
        const SizedBox(width: 12),
        Expanded(
            child: Text(text,
                style:
                    const TextStyle(fontSize: 13, color: FidelColors.primary))),
      ]);

  /// Deletion leaves a disabled neutral shell, not the removed learner's glyphs.
  Widget _removedShell() => Column(children: [
        Text('0 / $removedLength'),
        const SizedBox(height: 12),
        Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              for (var index = 0; index < (removedChoices ?? 0); index++)
                SizedBox(
                    width: 92,
                    height: 94,
                    child: OutlinedButton(
                        onPressed: null,
                        child: const FittedBox(
                            child: Text('·', style: TextStyle(fontSize: 40))))),
            ]),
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

  Widget _completion(BuildContext context, GameRound session) {
    final view = lifecycle.stamp();
    return Container(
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
                onPressed: controlsBusy
                    ? null
                    : () => start(expectedGame: session, expectedView: view),
                child: Text(tr('Practice again', 'እንደገና ተለማመድ')))),
        if (failed && message.isNotEmpty) ...[
          const SizedBox(height: 14),
          _notice(message, error: true),
        ],
      ]),
    );
  }
}
