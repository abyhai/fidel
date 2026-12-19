import 'package:fidel_kids/core/localization/fidel_language_scope.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/celebration_frame.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/fidel_choice_chip.dart';
import '../../core/design/mascot.dart';
import '../../core/games/framework/game_configuration.dart';
import '../../core/games/framework/game_round.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_game_driver.dart';
import '../../core/learning/evidence_providers.dart';
import 'game_evidence_status.dart';
import 'game_lifecycle_controls.dart';
import 'learner_switch_providers.dart';
import 'life_play_screen.dart';
import 'matching_framework_providers.dart';
import 'presentation/game_adventure_grid.dart';
import 'presentation/game_presentation_catalog.dart';
import 'presentation/game_presentation_providers.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key, required this.amharic});
  final bool amharic;
  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  bool get amharic =>
      FidelLanguageScope.amharicOf(context, fallback: widget.amharic);
  late EvidenceGameDriver driver;
  late final GameLifecycleBridge lifecycle;
  final Object switchOwner = Object();
  void Function()? unregisterSwitch;
  String? launchLearnerId;
  GameRound? session;
  GamePresentation? activePresentation;
  // One answered card remains visible until Next; it is never used for writing.
  GamePrompt? answeredPrompt;
  FidelMessage? feedback;
  String? pickedGlyph;
  int? choiceOverride;
  FidelMessage? notice;
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(amharic).message(key, args);

  @override
  void initState() {
    super.initState();
    lifecycle = GameLifecycleBridge(
        driver: () => driver,
        round: () => session,
        storageBusy: () => storageBusy,
        mounted: () => mounted,
        active: () => gameViewIsActive(context),
        refresh: () {
          if (mounted) setState(() {});
        },
        reject: _rejectAcknowledgement,
        switchOwnerIdentity: switchOwner);
    _newDriver();
    unregisterSwitch = ref.read(learnerSwitchCoordinatorProvider).register(
        GameLearnerSwitchParticipant(
            ownerIdentity: switchOwner,
            driver: () => driver,
            round: () => session,
            launchLearnerId: () => launchLearnerId,
            busy: () => storageBusy,
            bridge: lifecycle,
            reset: resetAfterLearnerSwitch));
  }

  void _newDriver() {
    driver = ref.read(evidenceGameDriverFactoryProvider)();
    driver.addListener(_changed);
  }

  void _clearRound() {
    lifecycle.clear();
    launchLearnerId = null;
    session?.invalidate();
    session = null;
    activePresentation = null;
    answeredPrompt = null;
    feedback = null;
    pickedGlyph = null;
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      if (driver.requiresNewRound) _clearRound();
    });
  }

  bool get storageBusy => ref.read(learningStorageBusyProvider);
  int? get learnerNumber {
    final id = driver.learnerId;
    if (id == null) return null;
    final position = ref
            .read(journeyProvider)
            .snapshot
            ?.profiles
            .indexWhere((profile) => profile.id == id) ??
        -1;
    return position < 0 ? null : position + 1;
  }

  bool get learnerRemoved => driver.learnerId != null && learnerNumber == null;
  bool get blocked =>
      lifecycle.blocked ||
      storageBusy ||
      driver.busy ||
      driver.hasPending ||
      driver.requiresNewRound ||
      learnerRemoved;
  bool hinted(String promptId) =>
      driver.session?.prompt?.id == promptId &&
      driver.session?.prompt?.hintUsed == true;

  int get choiceCount {
    final snapshot = ref.read(journeyProvider).snapshot;
    final child = snapshot?.activeProfile;
    return choiceOverride ??
        (child == null ? 3 : MatchingDefaults(child.ageBand).choices);
  }

  int get menuLength {
    final child = ref.read(journeyProvider).snapshot?.activeProfile;
    return child == null ? 5 : MatchingDefaults(child.ageBand).length;
  }

  void _rejectAcknowledgement(GameRound candidate) {
    candidate.invalidate();
    if (!mounted) return;
    driver.removeListener(_changed);
    driver.dispose();
    _newDriver();
    setState(() {
      _clearRound();
      notice = FidelMessage('s_1cf6997a36dc');
    });
  }

  Future<void> start(
      {GameViewStamp? expectedView,
      GamePresentationCatalog? expectedCatalog}) async {
    if (expectedView != null && !lifecycle.accepts(expectedView)) return;
    if (expectedCatalog != null &&
        !identical(
            ref.read(gamePresentationCatalogProvider), expectedCatalog)) {
      return;
    }
    if (!mounted || (session != null && !driver.requiresNewRound)) return;
    if (storageBusy || driver.busy || driver.hasPending) return;
    final child = ref.read(journeyProvider).snapshot?.activeProfile;
    if (child == null) {
      setState(() => notice = FidelMessage('s_a0e7d11bde12'));
      return;
    }
    if (driver.requiresNewRound ||
        (session == null && driver.session?.session.terminal == true)) {
      _clearRound();
      driver.removeListener(_changed);
      driver.dispose();
      _newDriver();
    }
    final presentation = ref.read(gamePresentationCatalogProvider).featured;
    final candidate = ref.read(matchingRoundFactoryProvider)(
        presentation.definitionId,
        MatchingConfiguration(ageBand: child.ageBand, choices: choiceOverride));
    final writing = driver;
    launchLearnerId = child.id;
    await writing.start(
        learnerId: child.id,
        activity: candidate.activity,
        plannedItemCount: candidate.plannedItemCount,
        onCommitted: () {
          if (!mounted || !identical(driver, writing)) {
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
              session = candidate;
              activePresentation = presentation;
              answeredPrompt = null;
              feedback = null;
              pickedGlyph = null;
              notice = null;
            });
          } on StateError {
            _rejectAcknowledgement(candidate);
          }
        });
  }

  Future<void> answer(GameRound game, GamePrompt prompt, String choiceId,
      {required GameViewStamp expectedView}) async {
    if (!lifecycle.accepts(expectedView)) return;
    if (!mounted || !identical(session, game) || blocked) return;
    final evaluated = game.evaluate(choiceId, prompt: prompt);
    if (evaluated == null) return;
    final writing = driver;
    await writing.answer(
        promptId: prompt.id,
        target: prompt.targetGlyph,
        correct: evaluated.correct,
        onCommitted: () {
          if (!mounted ||
              !identical(session, game) ||
              !identical(driver, writing)) {
            game.invalidate();
            return;
          }
          try {
            final committed = writing.session;
            if (committed == null || writing.requiresNewRound) {
              throw StateError('The round ended before acknowledgement');
            }
            game.acknowledgeAnswer(evaluated, committed: committed);
            setState(() {
              answeredPrompt = game.awaitingAdvance ? prompt : null;
              pickedGlyph = evaluated.choice.glyph;
              feedback = evaluated.correct
                  ? FidelMessage('s_07ab99780e0d')
                  : FidelMessage('s_673ab0b30a8f');
            });
          } on StateError {
            _rejectAcknowledgement(game);
          }
        });
  }

  Future<void> hint(GameRound game, GamePrompt prompt,
      {required GameViewStamp expectedView}) async {
    if (!lifecycle.accepts(expectedView)) return;
    if (!mounted ||
        !identical(session, game) ||
        blocked ||
        !game.supportsHint ||
        !identical(game.currentPrompt, prompt) ||
        hinted(prompt.id)) {
      return;
    }
    final writing = driver;
    await writing.hint(
        promptId: prompt.id,
        target: prompt.targetGlyph,
        onCommitted: () {
          if (!mounted ||
              !identical(session, game) ||
              !identical(driver, writing)) {
            game.invalidate();
            return;
          }
          try {
            final committed = writing.session;
            if (committed == null || writing.requiresNewRound) {
              throw StateError('The round ended before acknowledgement');
            }
            game.acknowledgeHint(prompt, committed: committed);
            setState(() {
              answeredPrompt = null;
              feedback = FidelMessage('s_b292b8532dff');
            });
          } on StateError {
            _rejectAcknowledgement(game);
          }
        });
  }

  void reset(GameRound expected, {required GameViewStamp expectedView}) {
    if (!mounted ||
        !lifecycle.accepts(expectedView) ||
        !expected.finished ||
        !identical(session, expected) ||
        storageBusy ||
        driver.busy ||
        driver.hasPending) {
      return;
    }
    _returnToMenu();
  }

  void _returnToMenu() {
    if (!mounted) return;
    driver.removeListener(_changed);
    driver.dispose();
    _newDriver();
    setState(() {
      _clearRound();
      notice = null;
    });
  }

  bool resetAfterLearnerSwitch(Object expectedDriver) {
    if (!mounted ||
        !identical(driver, expectedDriver) ||
        driver.busy ||
        driver.hasPending) {
      return false;
    }
    choiceOverride = null;
    _returnToMenu();
    return true;
  }

  void requestLeave(GameViewStamp stamp) {
    lifecycle.retire(stamp,
        onRetired: _returnToMenu,
        confirm: () => confirmGameRetirement(context, amharic: amharic));
  }

  void requestRestart(GameViewStamp stamp) {
    lifecycle.retire(stamp,
        onRetired: _returnToMenu,
        confirm: () =>
            confirmGameRetirement(context, amharic: amharic, restarting: true));
  }

  @override
  void dispose() {
    unregisterSwitch?.call();
    _clearRound();
    driver.removeListener(_changed);
    driver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(journeyProvider.select((state) => state.snapshot));
    ref.listen(journeyProvider.select((state) => state.snapshot),
        (_, snapshot) {
      final id = driver.learnerId ?? launchLearnerId;
      if (id != null &&
          snapshot != null &&
          !snapshot.profiles.any((profile) => profile.id == id)) {
        final unbound = driver.learnerId == null;
        _clearRound();
        if (unbound) {
          // Dispose fences an outstanding load/late ACK without issuing writes.
          driver.removeListener(_changed);
          driver.dispose();
          _newDriver();
        } else {
          driver.reconcile();
        }
      }
    });
    final busy = ref.watch(learningStorageBusyProvider);
    final removed = learnerRemoved;
    if (driver.checkExpiry(notify: false) ||
        session?.invalidated == true ||
        driver.requiresNewRound ||
        removed) {
      _clearRound();
    }
    final game = driver.session == null || removed ? null : session;
    final view = lifecycle.stamp();
    return GameRouteExitGuard(
        bridge: lifecycle,
        rootTab: true,
        onExit: requestLeave,
        child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
            children: [
              Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (game == null)
                              GameEvidenceStatus(
                                  driver: driver,
                                  onRetry: () => lifecycle.retry(view),
                                  amharic: amharic,
                                  storageBusy: busy),
                            if (notice != null)
                              Text(notice!.resolve(amharic),
                                  style: const TextStyle(
                                      color: FidelColors.primary)),
                            if (removed) Text(tr('s_37fc2a27a77e')),
                            if (game != null &&
                                ref.watch(activeChildProvider) !=
                                    driver.learnerId)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                      tr('s_0df189f6882e', [learnerNumber]))),
                            game == null
                                ? _menu(context)
                                : _activity(context, game),
                          ]))),
            ]));
  }

  Widget _menu(BuildContext context) {
    final view = lifecycle.stamp();
    final catalog = ref.watch(gamePresentationCatalogProvider);
    final featured = catalog.featured;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('s_47efac415794'),
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(tr('s_b4e24946b651'),
            style: const TextStyle(color: FidelColors.muted)),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
              color: FidelColors.paper,
              border: Border.all(color: FidelColors.border),
              borderRadius: BorderRadius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 190, child: _DetectiveArt()),
            Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(featured.title.resolve(amharic: amharic),
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(featured.subtitle.resolve(amharic: amharic)),
                    const SizedBox(height: 22),
                    Text(tr('s_0ea341994641'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final count in [2, 3, 4])
                        FidelChoiceChip(
                          label: tr('s_48c6fd72fb6c', [count]),
                          selected: choiceCount == count,
                          onSelected:
                              storageBusy || driver.busy || driver.hasPending
                                  ? null
                                  : (_) {
                                      if (lifecycle.accepts(view) &&
                                          !lifecycle.blocked) {
                                        setState(() => choiceOverride = count);
                                      }
                                    },
                        ),
                    ]),
                    const SizedBox(height: 18),
                    SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed:
                              storageBusy || driver.busy || driver.hasPending
                                  ? null
                                  : () => start(
                                      expectedView: view,
                                      expectedCatalog: catalog),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(
                                child: Text(tr('s_18f2cc1ca62b'),
                                    textAlign: TextAlign.center)),
                            const SizedBox(width: 12),
                            const FidelIcon(FidelIconType.arrow,
                                size: 20, color: Colors.white),
                          ]),
                        )),
                    const SizedBox(height: 10),
                    Center(
                        child: Text(tr('s_611c478c3096', [menuLength]),
                            style: const TextStyle(
                                fontSize: 12, color: FidelColors.muted))),
                  ],
                )),
          ]),
        ),
        const SizedBox(height: 24),
        Text(tr('s_48db964a80e6'),
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 14),
        GameAdventureGrid(
            catalog: catalog,
            amharic: amharic,
            onOpen: lifecycle.blocked
                ? null
                : (entry) => _openAdventure(entry, catalog, view)),
        const SizedBox(height: 24),
        Card(
          color: FidelColors.peach,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('life.title'),
                    style: Theme.of(context).textTheme.titleLarge),
                Text(tr('life.entry')),
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: const ValueKey('open-life-play'),
                  onPressed: lifecycle.blocked ||
                          storageBusy ||
                          ref.watch(activeChildProvider) == null
                      ? null
                      : () => _openLifePlay(view),
                  icon: const Icon(Icons.restaurant),
                  label: Text(tr('life.open')),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openLifePlay(GameViewStamp view) async {
    if (!mounted ||
        !lifecycle.accepts(view) ||
        lifecycle.blocked ||
        storageBusy) {
      return;
    }
    await lifecycle.retire(view, onRetired: () {
      if (!mounted ||
          !gameViewIsActive(context) ||
          lifecycle.blocked ||
          storageBusy ||
          !identical(lifecycle.driver(), view.driver) ||
          !identical(lifecycle.round(), view.round)) {
        return;
      }
      final child = ref.read(journeyProvider).snapshot?.activeProfile;
      if (child == null) return;
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => LifePlayScreen(profile: child, amharic: amharic)));
    });
  }

  Future<void> _openAdventure(GamePresentation entry,
      GamePresentationCatalog catalog, GameViewStamp view) async {
    bool current() =>
        mounted &&
        lifecycle.accepts(view) &&
        !lifecycle.blocked &&
        identical(ref.read(gamePresentationCatalogProvider), catalog);
    if (!current() || entry.destination is! AdventureGameDestination) return;
    await lifecycle.retire(view, onRetired: () {
      if (!mounted ||
          !gameViewIsActive(context) ||
          !identical(lifecycle.driver(), view.driver) ||
          !identical(lifecycle.round(), view.round) ||
          lifecycle.blocked ||
          !identical(ref.read(gamePresentationCatalogProvider), catalog)) {
        return;
      }
      final retiredView = lifecycle.stamp();
      final child = (entry.destination as AdventureGameDestination)
          .build(amharic: amharic);
      if (!lifecycle.accepts(retiredView) ||
          lifecycle.blocked ||
          !identical(ref.read(gamePresentationCatalogProvider), catalog)) {
        return;
      }
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => child));
    });
  }

  Widget _activity(BuildContext context, GameRound game) {
    final question = game.currentPrompt ?? answeredPrompt;
    final view = lifecycle.stamp();
    if (game.invalidated) {
      answeredPrompt = null;
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!game.finished)
          GameLifecycleControls(
              bridge: lifecycle,
              amharic: amharic,
              onRestart: requestRestart,
              onLeave: requestLeave,
              leaveLabel: tr('s_2fa1ab2bbc3f'))
        else
          Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                  onPressed: blocked ? null : () => requestLeave(view),
                  child: Text(tr('s_2fa1ab2bbc3f')))),
        const SizedBox(height: 12),
        Text(
            activePresentation?.title.resolve(amharic: amharic) ??
                tr('s_a7e5d5ee8e0a'),
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 20),
        Semantics(
            label: tr('s_10d38372b9ce',
                [game.completedItemCount, game.plannedItemCount]),
            child: Row(children: [
              for (var i = 0; i < game.plannedItemCount; i++)
                Expanded(
                    child: Container(
                        height: 7,
                        margin: EdgeInsets.only(
                            right: i == game.plannedItemCount - 1 ? 0 : 6),
                        decoration: BoxDecoration(
                            color: i < game.completedItemCount
                                ? FidelColors.primary
                                : FidelColors.border,
                            borderRadius: BorderRadius.circular(8)))),
            ])),
        const SizedBox(height: 10),
        Text('${game.completedItemCount} / ${game.plannedItemCount}',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, color: FidelColors.muted)),
        const SizedBox(height: 20),
        if (game.finished)
          _completion(context, game)
        else if (question != null && !lifecycle.showPausePanel) ...[
          Text(tr('s_384c84188800'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Semantics(
              label: tr('s_381364c35623', [question.targetGlyph]),
              child: ExcludeSemantics(
                  child: Center(
                      child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                    color: FidelColors.lavender,
                    borderRadius: BorderRadius.circular(48),
                    border: Border.all(color: FidelColors.coral, width: 1.5)),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: MediaQuery.of(context).disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: Padding(
                      key: ValueKey(question.id),
                      padding: const EdgeInsets.all(16),
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(question.targetGlyph,
                              style: const TextStyle(
                                  fontSize: 92,
                                  height: 1.4,
                                  color: FidelColors.primary)))),
                ),
              )))),
          const SizedBox(height: 28),
          Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: question.choices.map((choice) {
                final glyph = choice.glyph;
                return DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: game.awaitingAdvance
                          ? []
                          : [
                              BoxShadow(
                                color:
                                    FidelColors.primary.withValues(alpha: .18),
                                offset: const Offset(0, 5),
                              )
                            ],
                    ),
                    child: SizedBox(
                        width: 92,
                        height: 94,
                        child: OutlinedButton(
                          onPressed:
                              game.awaitingAdvance || blocked || !choice.enabled
                                  ? null
                                  : () => answer(game, question, choice.id,
                                      expectedView: view),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            disabledForegroundColor: FidelColors.primary,
                            backgroundColor: pickedGlyph == glyph
                                ? (game.awaitingAdvance
                                    ? FidelColors.mint
                                    : FidelColors.peach)
                                : FidelColors.sky,
                            side: BorderSide(
                                width: pickedGlyph == glyph ? 2 : 1,
                                color: pickedGlyph == glyph
                                    ? FidelColors.primary
                                    : FidelColors.border),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24)),
                          ),
                          child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(glyph,
                                      style: const TextStyle(fontSize: 40)))),
                        )));
              }).toList()),
          const SizedBox(height: 18),
          GameEvidenceStatus(
              driver: driver,
              onRetry: () => lifecycle.retry(view),
              amharic: amharic,
              storageBusy: ref.watch(learningStorageBusyProvider)),
          if (feedback != null)
            Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: game.awaitingAdvance
                          ? FidelColors.mint
                          : FidelColors.peach,
                      borderRadius: BorderRadius.circular(18)),
                  child: Text(feedback!.resolve(amharic),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: FidelColors.primary)),
                )),
          const SizedBox(height: 12),
          if (game.awaitingAdvance)
            FilledButton(
                onPressed: blocked
                    ? null
                    : () {
                        if (!mounted ||
                            !lifecycle.accepts(view) ||
                            !identical(session, game) ||
                            !identical(answeredPrompt, question) ||
                            blocked ||
                            !game.awaitingAdvance ||
                            game.finished) {
                          return;
                        }
                        setState(() {
                          game.advance();
                          answeredPrompt = null;
                          feedback = null;
                          pickedGlyph = null;
                        });
                      },
                child: Text(tr('s_bcfbf4f173ae')))
          else
            Center(
                child: TextButton.icon(
              icon: const FidelIcon(FidelIconType.spark,
                  size: 18, color: FidelColors.primary),
              onPressed: blocked || hinted(question.id)
                  ? null
                  : () => hint(game, question, expectedView: view),
              label: Text(tr('s_e0ff7d5aa278')),
            )),
        ],
      ],
    );
  }

  Widget _completion(BuildContext context, GameRound game) {
    final view = lifecycle.stamp();
    return CelebrationFrame(
        child: Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
          color: FidelColors.paper,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: FidelColors.border)),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(36),
          child: const ColoredBox(
              color: FidelColors.sunbeam,
              child: MascotImage(mascot: FidelMascot.anbessa, size: 160)),
        ),
        const SizedBox(height: 18),
        Semantics(
            liveRegion: true,
            child: Text(tr('s_62b62d03f8fa'),
                style: Theme.of(context).textTheme.headlineMedium)),
        const SizedBox(height: 8),
        Text(tr('s_62660d02b92e', [game.plannedItemCount]),
            textAlign: TextAlign.center),
        const SizedBox(height: 20),
        Text(tr('s_48dfcbf337e1', [game.independentCorrect]),
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontWeight: FontWeight.w800, color: FidelColors.primary)),
        const SizedBox(height: 24),
        SizedBox(
            width: double.infinity,
            child: FilledButton(
                onPressed:
                    blocked ? null : () => reset(game, expectedView: view),
                child: Text(tr('s_3b069a154712')))),
      ]),
    ));
  }
}

class _DetectiveArt extends StatelessWidget {
  const _DetectiveArt();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: FidelColors.sky,
        child: LayoutBuilder(
            builder: (context, constraints) => Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                        left: constraints.maxWidth >= 600
                            ? constraints.maxWidth * .2
                            : 12,
                        top: 40,
                        child: Transform.rotate(
                            angle: -.16,
                            child: _artTile('ሀ', FidelColors.lavender))),
                    Positioned(
                        right: constraints.maxWidth >= 600
                            ? constraints.maxWidth * .2
                            : 12,
                        top: 32,
                        child: Transform.rotate(
                            angle: .15,
                            child: _artTile('ሁ', FidelColors.gold))),
                    Container(
                        width: 136,
                        height: 172,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                            color: FidelColors.peach,
                            borderRadius: BorderRadius.circular(36)),
                        child: const MascotImage(
                            mascot: FidelMascot.anbessa, size: 172)),
                    Positioned(
                      left: constraints.maxWidth / 2 + 34,
                      bottom: 20,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: FidelColors.primary,
                            borderRadius: BorderRadius.circular(20),
                            border:
                                Border.all(color: FidelColors.paper, width: 3)),
                        child: const FidelIcon(FidelIconType.search,
                            size: 26, color: Colors.white),
                      ),
                    ),
                    const Positioned(
                        top: 18,
                        right: 24,
                        child: FidelIcon(FidelIconType.spark,
                            size: 22, color: FidelColors.primary)),
                    const Positioned(
                        bottom: 18,
                        left: 26,
                        child: FidelIcon(FidelIconType.spark,
                            size: 14, color: FidelColors.primary)),
                  ],
                )),
      );

  Widget _artTile(String glyph, Color color) => ExcludeSemantics(
        child: Container(
            width: 58,
            height: 70,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(20)),
            child: Text(glyph,
                style:
                    const TextStyle(fontSize: 42, color: FidelColors.primary))),
      );
}
