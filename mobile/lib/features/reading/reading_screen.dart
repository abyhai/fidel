import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/reading/reading_catalog.dart';
import 'reading_library_controls.dart';
import 'story_forest_screen.dart';
import 'word_illustration.dart';
import '../../core/design/celebration_frame.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/reading/vocabulary.dart';
import '../../core/games/framework/game_configuration.dart';
import '../../core/games/framework/game_round.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_game_driver.dart';
import '../../core/learning/evidence_providers.dart';
import '../games/game_evidence_status.dart';
import '../games/game_lifecycle_controls.dart';
import '../games/learner_switch_providers.dart';
import '../games/matching_framework_providers.dart';
import '../games/presentation/game_presentation_providers.dart';

class ReadingScreen extends ConsumerStatefulWidget {
  const ReadingScreen({super.key, required this.amharic});
  final bool amharic;

  @override
  ConsumerState<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends ConsumerState<ReadingScreen> {
  int index = 0;
  ReadingCategory? category;
  bool largeText = false;
  List<int> get visibleWords => [
        for (var i = 0; i < ReadingCatalog.bundled.words.length; i++)
          if (category == null ||
              ReadingCatalog.bundled.words[i].category == category)
            i,
      ];
  GameRound? builder;
  // Only the last tile layout is kept for the disabled completion view; no
  // target, learner identity or additional outcome history is copied here.
  List<GameChoice>? completedTiles;
  late final GameLifecycleBridge lifecycle;
  final Object switchOwner = Object();
  void Function()? unregisterSwitch;
  String? launchLearnerId;
  String? feedback;
  bool? correct;
  EvidenceGameDriver? _evidence;
  EvidenceGameDriver get evidence => _evidence!;
  String? startMessage;
  String tr(String en, String am) => widget.amharic ? am : en;

  @override
  void initState() {
    super.initState();
    lifecycle = GameLifecycleBridge(
        driver: () => evidence,
        round: () => builder,
        storageBusy: () => ref.read(learningStorageBusyProvider),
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
            round: () => builder,
            launchLearnerId: () => launchLearnerId,
            busy: () => ref.read(learningStorageBusyProvider),
            bridge: lifecycle,
            reset: resetAfterLearnerSwitch));
  }

  void _clearRound() {
    lifecycle.clear();
    launchLearnerId = null;
    builder?.invalidate();
    builder = null;
    completedTiles = null;
    correct = null;
    feedback = null;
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
      if (evidence.requiresNewRound) _clearRound();
    });
  }

  void _rejectAcknowledgement(GameRound candidate) {
    candidate.invalidate();
    if (!mounted) return;
    replaceEvidence();
    setState(() {
      _clearRound();
      startMessage =
          tr('This round ended. Start a new round.', 'ይህ ዙር አልቋል። አዲስ ዙር ጀምር።');
    });
  }

  @override
  void dispose() {
    unregisterSwitch?.call();
    _clearRound();
    _evidence?.removeListener(evidenceChanged);
    _evidence?.dispose();
    super.dispose();
  }

  void turnTo(int next,
      {int? expectedIndex,
      EvidenceGameDriver? expectedDriver,
      required GameViewStamp stamp}) {
    if (!mounted ||
        !lifecycle.accepts(stamp) ||
        lifecycle.blocked ||
        evidence.busy ||
        evidence.hasPending ||
        ref.read(learningStorageBusyProvider)) {
      return;
    }
    if ((expectedIndex != null && expectedIndex != index) ||
        (expectedDriver != null && !identical(expectedDriver, evidence))) {
      return;
    }
    if (next < 0 || next >= vocabulary.length || next == index) return;
    lifecycle.retire(stamp,
        onRetired: () => _navigateTo(gameViewIsActive(context) ? next : index));
  }

  void _navigateTo(int next) {
    _clearRound();
    replaceEvidence();
    setState(() {
      index = next;
      startMessage = null;
    });
  }

  void _returnToIntro() => _navigateTo(index);

  void filterWords(ReadingCategory? next, GameViewStamp stamp) {
    if (next == category ||
        !lifecycle.accepts(stamp) ||
        lifecycle.blocked ||
        evidence.busy ||
        evidence.hasPending ||
        ref.read(learningStorageBusyProvider)) {
      return;
    }
    lifecycle.retire(stamp, onRetired: () {
      if (!mounted || !gameViewIsActive(context)) return;
      category = next;
      _navigateTo(visibleWords.first);
    });
  }

  void openStories(GameViewStamp stamp) {
    if (!lifecycle.accepts(stamp) ||
        lifecycle.blocked ||
        evidence.busy ||
        evidence.hasPending ||
        ref.read(learningStorageBusyProvider)) {
      return;
    }
    lifecycle.retire(stamp,
        onRetired: () {
          if (!mounted || !gameViewIsActive(context)) return;
          _returnToIntro();
          Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => StoryForestScreen(amharic: widget.amharic)));
        },
        confirm: () => confirmGameRetirement(context, amharic: widget.amharic));
  }

  bool resetAfterLearnerSwitch(Object expectedDriver) {
    if (!mounted ||
        !identical(evidence, expectedDriver) ||
        evidence.busy ||
        evidence.hasPending) {
      return false;
    }
    category = null;
    _navigateTo(0);
    return true;
  }

  void requestRestart(GameViewStamp stamp) {
    lifecycle.retire(stamp,
        onRetired: _returnToIntro,
        confirm: () => confirmGameRetirement(context,
            amharic: widget.amharic, restarting: true));
  }

  void requestLeave(GameViewStamp stamp) {
    lifecycle.retire(stamp,
        onRetired: _returnToIntro,
        confirm: () => confirmGameRetirement(context, amharic: widget.amharic));
  }

  Future<void> startBuilding(
      {int? expectedIndex,
      EvidenceGameDriver? expectedDriver,
      required GameViewStamp stamp}) async {
    if (!mounted ||
        !lifecycle.accepts(stamp) ||
        lifecycle.blocked ||
        (expectedIndex != null && index != expectedIndex) ||
        (expectedDriver != null && !identical(expectedDriver, evidence)) ||
        (builder != null && !builder!.finished)) {
      return;
    }
    if (ref.read(learningStorageBusyProvider) ||
        (evidence.hasPending && !evidence.requiresNewRound)) {
      return;
    }
    final child = ref.read(journeyProvider).snapshot?.activeProfile;
    if (child == null) {
      setState(() => startMessage = tr(
          'Choose an explorer in Family first.', 'መጀመሪያ በቤተሰብ ውስጥ ተጫዋች ምረጥ።'));
      return;
    }
    if (evidence.session != null || evidence.requiresNewRound) {
      _clearRound();
      replaceEvidence();
    }
    final selectedIndex = index;
    final candidate = ref.read(gameRoundFactoryProvider)(
        'word-builder', WordBuilderConfiguration(vocabulary[index]));
    final writing = evidence;
    launchLearnerId = child.id;
    await writing.start(
        learnerId: child.id,
        activity: candidate.activity,
        plannedItemCount: candidate.plannedItemCount,
        onCommitted: () {
          if (!mounted ||
              !identical(evidence, writing) ||
              index != selectedIndex) {
            candidate.invalidate();
            return;
          }
          try {
            final committed = writing.session;
            if (committed == null || writing.requiresNewRound) {
              throw StateError('The round ended before acknowledgement');
            }
            candidate.bind(committed);
            if (candidate.currentPrompt == null) {
              throw StateError('The word prompt is unavailable');
            }
            setState(() {
              builder = candidate;
              completedTiles = null;
              feedback = null;
              correct = null;
              startMessage = null;
            });
          } on StateError {
            _rejectAcknowledgement(candidate);
          }
        });
  }

  Future<void> selectTile(GameRound game, GamePrompt prompt, String choiceId,
      GameViewStamp stamp) async {
    if (!mounted ||
        !lifecycle.accepts(stamp) ||
        lifecycle.showPausePanel ||
        lifecycle.blocked ||
        !identical(builder, game) ||
        evidence.busy ||
        ref.read(learningStorageBusyProvider) ||
        evidence.hasPending ||
        evidence.requiresNewRound) {
      return;
    }
    final evaluated = game.evaluate(choiceId, prompt: prompt);
    if (evaluated == null) return;
    final writing = evidence;
    await writing.answer(
        promptId: prompt.id,
        target: prompt.targetGlyph,
        correct: evaluated.correct,
        onCommitted: () {
          if (!mounted ||
              !identical(builder, game) ||
              !identical(evidence, writing)) {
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
              completedTiles = game.finished ? prompt.choices : null;
              correct = evaluated.correct;
              feedback = evaluated.correct
                  ? tr('Well done!', 'በጣም ጥሩ!')
                  : tr('Try again', 'እንደገና ሞክር');
            });
          } on StateError {
            _rejectAcknowledgement(game);
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(journeyProvider.select((state) => state.snapshot),
        (_, snapshot) {
      final id = evidence.learnerId ?? launchLearnerId;
      if (id != null &&
          snapshot != null &&
          !snapshot.profiles.any((profile) => profile.id == id)) {
        final unbound = evidence.learnerId == null;
        _clearRound();
        if (unbound) {
          replaceEvidence();
        } else {
          evidence.reconcile();
        }
      }
    });
    final snapshot = ref.watch(journeyProvider).snapshot;
    final learnerId = evidence.learnerId;
    final removed = learnerId != null &&
        snapshot != null &&
        !snapshot.profiles.any((profile) => profile.id == learnerId);
    if (evidence.checkExpiry(notify: false) ||
        evidence.requiresNewRound ||
        builder?.invalidated == true ||
        removed) {
      _clearRound();
    }
    final current = builder;
    final prompt = current?.currentPrompt;
    if (current?.invalidated == true) _clearRound();
    final word = vocabulary[index];
    final visible = visibleWords;
    final visibleIndex = visible.indexOf(index);
    final wordIndex = index;
    final round = evidence;
    final game = builder;
    final question = game == null ? null : prompt;
    final position = game?.completedItemCount ?? 0;
    final built = word.letters.take(position).join();
    final tiles = question?.choices ?? completedTiles ?? const <GameChoice>[];
    final storageBusy = ref.watch(learningStorageBusyProvider);
    final blocked = storageBusy ||
        lifecycle.blocked ||
        lifecycle.showPausePanel ||
        evidence.busy ||
        evidence.hasPending ||
        evidence.requiresNewRound ||
        removed;
    final boundIndex = snapshot?.profiles
        .indexWhere((profile) => profile.id == evidence.learnerId);
    final theme = Theme.of(context).textTheme;
    final presentation =
        ref.watch(gamePresentationCatalogProvider).require('word-builder');
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final stamp = lifecycle.stamp();
    return GameRouteExitGuard(
        bridge: lifecycle,
        rootTab: true,
        onExit: requestLeave,
        child: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
              children: [
                Row(children: [
                  FidelIcon(presentation.icon,
                      size: 18, color: FidelColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(tr('Read with Buna', 'የንባብ ትምህርት'),
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: FidelColors.primary))),
                ]),
                const SizedBox(height: 12),
                Text(presentation.title.resolve(amharic: widget.amharic),
                    style: theme.headlineMedium),
                const SizedBox(height: 8),
                Text(presentation.subtitle.resolve(amharic: widget.amharic),
                    style:
                        const TextStyle(color: FidelColors.muted, height: 1.5)),
                const SizedBox(height: 24),
                ExpansionTile(
                  key: const PageStorageKey('reading-word-controls'),
                  expansionAnimationStyle: AnimationStyle(
                      duration: duration, reverseDuration: duration),
                  tilePadding: EdgeInsets.zero,
                  title: Text(tr('Explore words', 'ቃላትን እንመልከት')),
                  children: [
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final value in [null, ...ReadingCategory.values])
                        ChoiceChip(
                            label: Text(
                                readingCategoryLabel(value, widget.amharic)),
                            selected: category == value,
                            onSelected: blocked
                                ? null
                                : (_) => filterWords(value, stamp),
                            materialTapTargetSize:
                                MaterialTapTargetSize.padded),
                    ]),
                    const SizedBox(height: 12),
                    ReadingDisplayControl(
                        large: largeText,
                        amharic: widget.amharic,
                        onChanged: (value) =>
                            setState(() => largeText = value)),
                    const SizedBox(height: 12),
                  ],
                ),
                Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                        onPressed: blocked ? null : () => openStories(stamp),
                        child: Text(tr('Story Forest', 'የታሪክ ጫካ')))),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: Text(tr('Pick a word', 'ቃላት'),
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: FidelColors.muted))),
                  Text('${visibleIndex + 1} / ${visible.length}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: FidelColors.primary)),
                ]),
                const SizedBox(height: 10),
                Semantics(
                    label: tr('Choose a word', 'ቃላት'),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 8,
                      children: [
                        for (final i in visible)
                          Tooltip(
                            message: tr(
                                'Word ${i + 1}: ${vocabulary[i].meaning}',
                                vocabulary[i].word),
                            child: Semantics(
                              selected: index == i,
                              button: true,
                              label: tr(
                                  'Word ${i + 1}: ${vocabulary[i].meaning}',
                                  vocabulary[i].word),
                              child: Material(
                                color: index == i
                                    ? FidelColors.primary
                                    : FidelColors.lavender,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: lifecycle.blocked ||
                                          storageBusy ||
                                          evidence.hasPending ||
                                          evidence.busy
                                      ? null
                                      : () => turnTo(i,
                                          expectedIndex: wordIndex,
                                          expectedDriver: round,
                                          stamp: stamp),
                                  child: SizedBox(
                                      width: 60,
                                      height: 72,
                                      child: ExcludeSemantics(
                                          child: Column(children: [
                                        Expanded(
                                            child: Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              5, 4, 5, 0),
                                          child: CustomPaint(
                                              painter: WordIllustration(i),
                                              size: const Size(50, 42)),
                                        )),
                                        Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 4),
                                            child: Text('${i + 1}',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: index == i
                                                        ? FidelColors.paper
                                                        : FidelColors
                                                            .primary))),
                                      ]))),
                                ),
                              ),
                            ),
                          ),
                      ],
                    )),
                const SizedBox(height: 20),
                AnimatedSwitcher(
                    duration: duration,
                    child: Container(
                      key: ValueKey(index),
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                          color: FidelColors.paper,
                          border: Border.all(color: FidelColors.border),
                          borderRadius: BorderRadius.circular(28)),
                      child: LayoutBuilder(builder: (context, constraints) {
                        final illustration = SizedBox(
                            width: 208,
                            height: 176,
                            child: ExcludeSemantics(
                                child: CustomPaint(
                                    painter: WordIllustration(index))));
                        final description = Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: constraints.maxWidth >= 480
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.center,
                          children: [
                            Text(word.word,
                                style: TextStyle(
                                    fontSize: largeText ? 64 : 52,
                                    height: 1.4,
                                    fontWeight: FontWeight.w600,
                                    color: FidelColors.primary)),
                            Text(word.meaning,
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: FidelColors.muted)),
                            const SizedBox(height: 16),
                            Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                alignment: WrapAlignment.center,
                                children: [
                                  for (final glyph in word.letters)
                                    Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 5),
                                        decoration: BoxDecoration(
                                            color: FidelColors.sky,
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                        child: Text(glyph,
                                            style: const TextStyle(
                                                fontSize: 21,
                                                color: FidelColors.primary))),
                                ]),
                          ],
                        );
                        if (constraints.maxWidth >= 480) {
                          return Row(children: [
                            illustration,
                            const SizedBox(width: 32),
                            Expanded(child: description)
                          ]);
                        }
                        return Column(children: [
                          illustration,
                          const SizedBox(height: 12),
                          description
                        ]);
                      }),
                    )),
                const SizedBox(height: 20),
                if (game != null && !game.finished)
                  GameLifecycleControls(
                      bridge: lifecycle,
                      amharic: widget.amharic,
                      onRestart: requestRestart,
                      onLeave: requestLeave,
                      leaveLabel: tr('Leave word', 'ከቃሉ ውጣ')),
                if (game == null)
                  GameEvidenceStatus(
                      driver: evidence,
                      amharic: widget.amharic,
                      storageBusy: storageBusy,
                      onRetry: () => lifecycle.retry(stamp)),
                if (startMessage != null) ...[
                  Text(startMessage!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                ],
                if (game != null && boundIndex != null && boundIndex >= 0) ...[
                  Text(
                      tr('This round: Explorer ${boundIndex + 1}',
                          'ይህ ዙር፦ ተጫዋች ${boundIndex + 1}'),
                      style: const TextStyle(
                          color: FidelColors.primary,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                ],
                if (game == null)
                  FilledButton(
                      onPressed: storageBusy ||
                              evidence.hasPending ||
                              (evidence.hasPending &&
                                  !evidence.requiresNewRound)
                          ? null
                          : () => startBuilding(
                              expectedIndex: wordIndex,
                              expectedDriver: round,
                              stamp: stamp),
                      child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const FidelIcon(FidelIconType.spark,
                                  size: 21, color: FidelColors.paper),
                              const SizedBox(width: 10),
                              Flexible(
                                  child: Text(tr('Build this word', 'ቃሉን ሥራ'),
                                      textAlign: TextAlign.center)),
                            ],
                          )))
                else if (!lifecycle.showPausePanel)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                        color: FidelColors.paper,
                        border: Border.all(color: FidelColors.border),
                        borderRadius: BorderRadius.circular(24)),
                    child: Column(children: [
                      Text(
                          tr('Choose the letters in order',
                              'ፊደሎቹን በቅደም ተከተል ምረጥ'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: FidelColors.primary)),
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        label: tr(
                            '$position of ${word.letters.length} letters placed. $built',
                            built),
                        child: ExcludeSemantics(
                            child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                              for (var i = 0; i < word.letters.length; i++)
                                AnimatedContainer(
                                  duration: duration,
                                  constraints: const BoxConstraints(
                                      minWidth: 50, minHeight: 68),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                      color: i < position
                                          ? FidelColors.mint
                                          : FidelColors.sky,
                                      border: Border.all(
                                          color: i == position
                                              ? FidelColors.primary
                                              : FidelColors.border,
                                          width: i == position ? 2 : 1),
                                      borderRadius: BorderRadius.circular(14)),
                                  child: Text(
                                      i < position ? word.letters[i] : '·',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: 32,
                                          color: i < position
                                              ? FidelColors.primary
                                              : FidelColors.muted)),
                                ),
                            ])),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final choice in tiles)
                              DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: game.finished || !choice.enabled
                                        ? []
                                        : [
                                            BoxShadow(
                                              color: FidelColors.primary
                                                  .withValues(alpha: .18),
                                              offset: const Offset(0, 5),
                                            )
                                          ],
                                  ),
                                  child: OutlinedButton(
                                      key: ValueKey(
                                          'word-${choice.id.replaceAll('.', '-')}'),
                                      onPressed: blocked ||
                                              !choice.enabled ||
                                              game.finished
                                          ? null
                                          : () => selectTile(game, question!,
                                              choice.id, stamp),
                                      style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(60, 68),
                                          backgroundColor:
                                              (game.finished || !choice.enabled)
                                                  ? FidelColors.cream
                                                  : FidelColors.lavender,
                                          foregroundColor: FidelColors.primary,
                                          disabledForegroundColor: FidelColors
                                              .muted
                                              .withValues(alpha: 0.35),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16)),
                                          side: BorderSide(color: (game.finished || !choice.enabled) ? FidelColors.border : FidelColors.primary)),
                                      child: Text(choice.glyph, style: const TextStyle(fontSize: 30)))),
                          ]),
                      GameEvidenceStatus(
                          driver: evidence,
                          amharic: widget.amharic,
                          storageBusy: storageBusy,
                          onRetry: () => lifecycle.retry(stamp)),
                      if (feedback != null || game.finished) ...[
                        const SizedBox(height: 18),
                        if (game.finished)
                          CelebrationFrame(
                              child: _feedbackPanel(context, complete: true))
                        else
                          _feedbackPanel(context, complete: false),
                      ],
                      if (game.finished)
                        TextButton(
                            onPressed: storageBusy || evidence.hasPending
                                ? null
                                : () => startBuilding(
                                    expectedIndex: wordIndex,
                                    expectedDriver: round,
                                    stamp: stamp),
                            child: Text(tr('Build it again', 'እንደገና ሞክር'))),
                    ]),
                  ),
                const SizedBox(height: 20),
                Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      TextButton(
                          onPressed: lifecycle.blocked ||
                                  storageBusy ||
                                  evidence.hasPending ||
                                  visibleIndex == 0
                              ? null
                              : () => turnTo(visible[visibleIndex - 1],
                                  expectedIndex: wordIndex,
                                  expectedDriver: round,
                                  stamp: stamp),
                          child: Text(tr('Previous', 'ቀዳሚ'))),
                      TextButton(
                          onPressed: lifecycle.blocked ||
                                  storageBusy ||
                                  evidence.hasPending ||
                                  visibleIndex == visible.length - 1
                              ? null
                              : () => turnTo(visible[visibleIndex + 1],
                                  expectedIndex: wordIndex,
                                  expectedDriver: round,
                                  stamp: stamp),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(child: Text(tr('Next word', 'ቀጣይ ቃል'))),
                            const SizedBox(width: 8),
                            const FidelIcon(FidelIconType.arrow, size: 18),
                          ])),
                    ]),
              ]),
        )));
  }

  Widget _feedbackPanel(BuildContext context, {required bool complete}) =>
      Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: correct == true ? FidelColors.mint : FidelColors.peach,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(children: [
            if (complete) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: const ColoredBox(
                    color: FidelColors.sunbeam,
                    child: MascotImage(mascot: FidelMascot.buna, size: 132)),
              ),
              const SizedBox(height: 10),
            ] else
              FidelIcon(
                  correct == true ? FidelIconType.check : FidelIconType.heart,
                  size: 26,
                  color: FidelColors.primary),
            const SizedBox(height: 6),
            Text(complete ? tr('Word complete!', 'ተጠናቋል!') : feedback!,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: FidelColors.primary)),
            if (complete) ...[
              const SizedBox(height: 4),
              Text(tr('You did it! Buna is cheering for you.', 'በጣም ጥሩ!'),
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(fontSize: 13, color: FidelColors.muted)),
            ],
          ]),
        ),
      );
}
