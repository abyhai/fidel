import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/curriculum/curriculum_reference.dart';
import '../../core/curriculum/versioned_fidel_catalog.dart';
import '../../core/games/framework/game_configuration.dart';
import '../../core/games/framework/game_round.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_game_driver.dart';
import '../../core/learning/evidence_providers.dart';
import 'game_evidence_status.dart';
import 'game_lifecycle_controls.dart';
import 'learner_switch_providers.dart';
import 'matching_framework_providers.dart';

class FamilyTrainScreen extends ConsumerStatefulWidget {
  const FamilyTrainScreen({super.key, required this.amharic});
  final bool amharic;

  @override
  ConsumerState<FamilyTrainScreen> createState() => _FamilyTrainScreenState();
}

class _FamilyTrainScreenState extends ConsumerState<FamilyTrainScreen> {
  GameRound? round;
  CurriculumItemReference? trainFamily;
  late EvidenceGameDriver driver;
  String? feedback, picked, notice;
  bool? correct;
  late final GameLifecycleBridge lifecycle;
  final Object switchOwner = Object();
  void Function()? unregisterSwitch;
  String? launchLearnerId;
  String tr(String en, String am) => widget.amharic ? am : en;

  @override
  void initState() {
    super.initState();
    lifecycle = GameLifecycleBridge(
        driver: () => driver,
        round: () => round,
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
            round: () => round,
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
    round?.invalidate();
    round = null;
    trainFamily = null;
    feedback = null;
    picked = null;
    correct = null;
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
      storageBusy ||
      driver.busy ||
      driver.hasPending ||
      lifecycle.blocked ||
      lifecycle.showPausePanel ||
      driver.requiresNewRound ||
      learnerRemoved;
  bool hinted(String promptId) =>
      driver.session?.prompt?.id == promptId &&
      driver.session?.prompt?.hintUsed == true;

  List<String> get familyOrders {
    final reference = trainFamily;
    if (reference == null) return const [];
    final family = VersionedFidelCatalog.current.resolve(reference);
    if (family is! FidelFamilyDefinition) {
      throw StateError('The active train family is unavailable');
    }
    return family.glyphReferences
        .map((ref) => resolveGameGlyph(ref).glyph)
        .toList();
  }

  void _rejectAcknowledgement(GameRound candidate) {
    candidate.invalidate();
    if (!mounted) return;
    driver.removeListener(_changed);
    driver.dispose();
    _newDriver();
    setState(() {
      _clearRound();
      notice =
          tr('This round ended. Start a new round.', 'ይህ ዙር አልቋል። አዲስ ዙር ጀምር።');
    });
  }

  Future<void> start(
      {GameRound? expected, required GameViewStamp stamp}) async {
    if (!mounted || !lifecycle.accepts(stamp) || !identical(round, expected)) {
      return;
    }
    if (storageBusy || driver.busy || driver.hasPending) return;
    final child = ref.read(journeyProvider).snapshot?.activeProfile;
    if (child == null) {
      setState(() => notice = tr('Choose a learner in Family before starting.',
          'ከመጀመርህ በፊት በቤተሰብ ክፍል ተማሪ ምረጥ።'));
      return;
    }
    if (driver.requiresNewRound || driver.session != null) {
      _clearRound();
      driver.removeListener(_changed);
      driver.dispose();
      _newDriver();
    }
    final candidate = ref.read(gameRoundFactoryProvider)(
        'family-train', const FamilyTrainConfiguration());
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
            final prompt = candidate.currentPrompt;
            if (prompt == null) {
              throw StateError('The train prompt is unavailable');
            }
            setState(() {
              round = candidate;
              trainFamily = resolveGameGlyph(prompt.target).familyReference;
              feedback = null;
              picked = null;
              correct = null;
              notice = null;
            });
          } on StateError {
            _rejectAcknowledgement(candidate);
          }
        });
  }

  Future<void> answer(GameRound game, GamePrompt prompt, String choiceId,
      GameViewStamp stamp) async {
    if (!mounted ||
        !lifecycle.accepts(stamp) ||
        !identical(round, game) ||
        blocked) {
      return;
    }
    final evaluated = game.evaluate(choiceId, prompt: prompt);
    if (evaluated == null) return;
    final writing = driver;
    await writing.answer(
        promptId: prompt.id,
        target: prompt.targetGlyph,
        correct: evaluated.correct,
        onCommitted: () {
          if (!mounted ||
              !identical(round, game) ||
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
              picked = evaluated.choice.glyph;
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

  Future<void> hint(
      GameRound game, GamePrompt prompt, GameViewStamp stamp) async {
    if (!mounted ||
        !lifecycle.accepts(stamp) ||
        !identical(round, game) ||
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
              !identical(round, game) ||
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
              correct = null;
              picked = null;
              feedback = tr('Next letter: ${prompt.targetGlyph}',
                  'ቀጣይ ፊደል: ${prompt.targetGlyph}');
            });
          } on StateError {
            _rejectAcknowledgement(game);
          }
        });
  }

  void _returnToIntro() {
    _clearRound();
    driver.removeListener(_changed);
    driver.dispose();
    _newDriver();
    if (mounted) setState(() => notice = null);
  }

  bool resetAfterLearnerSwitch(Object expectedDriver) {
    if (!mounted ||
        !identical(driver, expectedDriver) ||
        driver.busy ||
        driver.hasPending) {
      return false;
    }
    _returnToIntro();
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
        confirm: () => confirmGameRetirement(context, amharic: widget.amharic),
        onRetired: () {
          _clearRound();
          if (!mounted) return;
          setState(() {});
          if (ModalRoute.of(context)?.isFirst == false) {
            popRetiredGameRoute(context, lifecycle, stamp.driver);
          }
        });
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
        driver.requiresNewRound ||
        round?.invalidated == true ||
        removed) {
      _clearRound();
    }
    final current = round;
    final prompt = current?.currentPrompt;
    if (current?.invalidated == true) _clearRound();
    final game = driver.session != null && !removed ? round : null;
    final question = game == null ? null : prompt;
    final activeRound = game != null;
    final position = game?.completedItemCount ?? 0;
    final orders = game == null ? const <String>[] : familyOrders;
    final stamp = lifecycle.stamp();
    return GameRouteExitGuard(
        bridge: lifecycle,
        rootTab: false,
        onExit: requestLeave,
        child: Scaffold(
          appBar: AppBar(title: Text(tr('Family Train', 'የፊደል ባቡር'))),
          body: SafeArea(
              child: Center(
                  child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                children: [
                  Text(tr('ALL ABOARD FOR A LITTLE DISCOVERY', 'የፊደል ባቡር'),
                      style: const TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w800,
                          color: FidelColors.primary)),
                  const SizedBox(height: 12),
                  Text(tr('One family. Seven stops.', 'ሰባቱን ፊደሎች እንማር።'),
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                      tr('Put the seven orders in sequence',
                          'ሰባቱን ፊደሎች በቅደም ተከተል አስቀምጥ'),
                      style: const TextStyle(
                          color: FidelColors.muted, height: 1.5)),
                  const SizedBox(height: 22),
                  if (!activeRound)
                    GameEvidenceStatus(
                        driver: driver,
                        amharic: widget.amharic,
                        storageBusy: busy,
                        onRetry: () => lifecycle.retry(stamp)),
                  if (notice != null)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(notice!)),
                  if (removed)
                    Text(tr(
                        'This learner was removed. Start a new round to continue.',
                        'ይህ ተማሪ ተወግዷል። ለመቀጠል አዲስ ዙር ጀምር።')),
                  if (activeRound &&
                      ref.watch(activeChildProvider) != driver.learnerId)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(tr(
                            'This round belongs to Explorer $learnerNumber.',
                            'ይህ ዙር የአሳሽ $learnerNumber ነው።'))),
                  if (activeRound && !game.finished)
                    GameLifecycleControls(
                        bridge: lifecycle,
                        amharic: widget.amharic,
                        onRestart: requestRestart,
                        onLeave: requestLeave),
                  if (!lifecycle.showPausePanel)
                    Container(
                      key: const ValueKey('train-assessed-board'),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                          color: FidelColors.paper,
                          border: Border.all(color: FidelColors.border),
                          borderRadius: BorderRadius.circular(28)),
                      child: Column(children: [
                        const SizedBox(
                            height: 124,
                            width: double.infinity,
                            child: ExcludeSemantics(
                                child: CustomPaint(painter: _TrainScene()))),
                        Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(tr('YOUR LETTER TRAIN', 'የፊደል ባቡር'),
                                    style: const TextStyle(
                                        fontSize: 11,
                                        letterSpacing: 1.3,
                                        fontWeight: FontWeight.w800,
                                        color: FidelColors.muted)),
                                const SizedBox(height: 16),
                                Wrap(
                                    spacing: 8,
                                    runSpacing: 12,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      for (var i = 0; i < 7; i++)
                                        _TrainCar(
                                            order: i + 1,
                                            glyph:
                                                i < position ? orders[i] : null,
                                            active: i == position,
                                            amharic: widget.amharic),
                                    ]),
                                const SizedBox(height: 18),
                                Semantics(
                                    label: tr('$position of 7 letters placed',
                                        '$position / 7'),
                                    child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                            value: position / 7,
                                            minHeight: 7,
                                            color: FidelColors.primary,
                                            backgroundColor:
                                                FidelColors.border))),
                                const SizedBox(height: 8),
                                Text('$position / 7',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: FidelColors.muted)),
                              ],
                            )),
                      ]),
                    ),
                  const SizedBox(height: 24),
                  if (!activeRound)
                    FilledButton(
                        onPressed: busy || driver.busy || driver.hasPending
                            ? null
                            : () => start(expected: null, stamp: stamp),
                        child: Text(tr('Start Family Train', 'የፊደል ባቡርን ጀምር')))
                  else if (!lifecycle.showPausePanel &&
                      !game.finished &&
                      question != null) ...[
                    Text(tr('Which letter comes next?', 'ቀጣዩን ፊደል ምረጥ'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 18),
                    Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final choice in question.choices)
                            SizedBox(
                                width: 80,
                                height: 84,
                                child: OutlinedButton(
                                  onPressed: blocked || !choice.enabled
                                      ? null
                                      : () => answer(
                                          game, question, choice.id, stamp),
                                  style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.all(12),
                                      backgroundColor: picked == choice.glyph
                                          ? (correct == true
                                              ? FidelColors.mint
                                              : FidelColors.peach)
                                          : FidelColors.lavender,
                                      disabledBackgroundColor: FidelColors.mint,
                                      disabledForegroundColor: FidelColors
                                          .primary
                                          .withValues(alpha: .45),
                                      side: BorderSide(
                                          color: picked == choice.glyph
                                              ? FidelColors.primary
                                              : FidelColors.border,
                                          width:
                                              picked == choice.glyph ? 2 : 1),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(22))),
                                  child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(choice.glyph,
                                          style:
                                              const TextStyle(fontSize: 38))),
                                )),
                        ]),
                    const SizedBox(height: 16),
                    GameEvidenceStatus(
                        driver: driver,
                        amharic: widget.amharic,
                        storageBusy: busy,
                        onRetry: () => lifecycle.retry(stamp)),
                    if (feedback != null) _feedback(),
                    Center(
                        child: TextButton.icon(
                            icon: const FidelIcon(FidelIconType.spark,
                                size: 18, color: FidelColors.primary),
                            onPressed: blocked || hinted(question.id)
                                ? null
                                : () => hint(game, question, stamp),
                            label: Text(tr('Hint', 'ፍንጭ')))),
                  ] else if (game.finished)
                    Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                            color: FidelColors.mint,
                            borderRadius: BorderRadius.circular(24)),
                        child: Column(children: [
                          const FidelIcon(FidelIconType.sun,
                              size: 48, color: FidelColors.primary),
                          const SizedBox(height: 14),
                          Semantics(
                              liveRegion: true,
                              child: Text(tr('Train complete!', 'ተጠናቋል!'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium)),
                          const SizedBox(height: 8),
                          Text(
                              tr('Seven letters, all together. Great exploring!',
                                  'በጣም ጥሩ!'),
                              textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          Text(
                              tr('Retries: ${game.completion?.incorrectCount ?? 0}',
                                  'ድጋሚ ሙከራ: ${game.completion?.incorrectCount ?? 0}'),
                              style: const TextStyle(
                                  fontSize: 13, color: FidelColors.muted)),
                          const SizedBox(height: 20),
                          SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                  onPressed: blocked
                                      ? null
                                      : () =>
                                          start(expected: game, stamp: stamp),
                                  child: Text(tr('Play again', 'እንደገና ተጫወት')))),
                        ])),
                ]),
          ))),
        ));
  }

  Widget _feedback() => Semantics(
      liveRegion: true,
      child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: correct == false ? FidelColors.peach : FidelColors.mint,
              borderRadius: BorderRadius.circular(18)),
          child: Text(feedback!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: FidelColors.primary))));
}

class _TrainCar extends StatelessWidget {
  const _TrainCar(
      {required this.order,
      required this.glyph,
      required this.active,
      required this.amharic});
  final int order;
  final String? glyph;
  final bool active, amharic;

  @override
  Widget build(BuildContext context) => Semantics(
        label: amharic
            ? '$order: ${glyph ?? ""}'
            : 'Order $order, ${glyph ?? "waiting"}',
        child: ExcludeSemantics(
            child: SizedBox(
          width: 66,
          height: 100,
          child: Stack(children: [
            Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 18,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                      color: glyph != null
                          ? FidelColors.mint
                          : active
                              ? FidelColors.gold
                              : FidelColors.sky,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color:
                              active ? FidelColors.primary : FidelColors.border,
                          width: active ? 2 : 1)),
                  child: Column(children: [
                    Text(order.toString().padLeft(2, '0'),
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: FidelColors.muted)),
                    Expanded(
                        child: Center(
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(glyph ?? '·',
                                    style: const TextStyle(
                                        fontSize: 32,
                                        color: FidelColors.primary))))),
                  ]),
                )),
            for (final left in [12.0, 42.0])
              Positioned(
                  left: left,
                  bottom: 10,
                  child: Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                          shape: BoxShape.circle, color: FidelColors.primary))),
            Positioned(
                left: 0,
                right: 0,
                bottom: 5,
                child: Container(height: 2, color: FidelColors.border)),
          ]),
        )),
      );
}

class _TrainScene extends CustomPainter {
  const _TrainScene();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = FidelColors.sky);
    canvas.drawCircle(
        Offset(size.width * .8, 28), 17, Paint()..color = FidelColors.gold);
    final hill = Path()
      ..moveTo(0, 100)
      ..quadraticBezierTo(size.width * .2, 12, size.width * .45, 83)
      ..quadraticBezierTo(size.width * .75, 25, size.width, 80)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = FidelColors.mint);
    final scale = min(1.0, size.width / 350);
    canvas.save();
    canvas.translate((size.width - 274 * scale) / 2, 16);
    canvas.scale(scale);
    final stroke = Paint()
      ..color = FidelColors.ink
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    void box(Rect rect, Color color, double radius) {
      final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas.drawRRect(shape, Paint()..color = color);
      canvas.drawRRect(shape, stroke);
    }

    canvas.drawLine(const Offset(-30, 99), const Offset(304, 99), stroke);
    for (var i = 0; i < 11; i++) {
      canvas.drawLine(Offset(-10 + i * 28, 101), Offset(-17 + i * 28, 107),
          stroke..strokeWidth = 2);
    }
    stroke.strokeWidth = 3;
    box(const Rect.fromLTWH(8, 49, 64, 32), FidelColors.coral, 8);
    box(const Rect.fromLTWH(52, 22, 38, 59), FidelColors.primary, 6);
    box(const Rect.fromLTWH(60, 30, 22, 23), FidelColors.paper, 4);
    box(const Rect.fromLTWH(19, 31, 13, 21), FidelColors.primary, 3);
    canvas.drawLine(const Offset(90, 76), const Offset(109, 76), stroke);
    canvas.drawLine(const Offset(179, 76), const Offset(197, 76), stroke);
    box(const Rect.fromLTWH(108, 37, 72, 44), FidelColors.gold, 8);
    box(const Rect.fromLTWH(197, 37, 72, 44), FidelColors.purple, 8);
    for (final x in [27.0, 69.0, 122.0, 165.0, 212.0, 254.0]) {
      canvas.drawCircle(Offset(x, 87), 10, Paint()..color = FidelColors.ink);
      canvas.drawCircle(Offset(x, 87), 3, Paint()..color = FidelColors.paper);
    }
    for (final x in [26.0, 35.0, 48.0]) {
      canvas.drawCircle(Offset(x, 20 - (x - 26) * .5), 5 + (x - 26) * .1,
          Paint()..color = FidelColors.paper.withValues(alpha: .8));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrainScene oldDelegate) => false;
}
