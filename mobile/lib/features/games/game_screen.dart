import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/celebration_frame.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/games/matching_game.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/learning/evidence_game_driver.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/learning/learning_evidence.dart';
import 'family_train_screen.dart';
import 'game_evidence_status.dart';
import 'personalized_practice.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key, required this.amharic});
  final bool amharic;
  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  late EvidenceGameDriver driver;
  MatchingSession? session;
  String? feedback;
  String? pickedGlyph;
  int choiceCount = 3;
  String? notice;
  String tr(String en, String am) => widget.amharic ? am : en;

  @override
  void initState() {
    super.initState();
    _newDriver();
  }

  void _newDriver() {
    driver = ref.read(evidenceGameDriverFactoryProvider)();
    driver.addListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      if (driver.requiresNewRound) {
        session = null;
        feedback = null;
        pickedGlyph = null;
      }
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
      driver.requiresNewRound ||
      learnerRemoved;
  bool hinted(String promptId) =>
      driver.session?.prompt?.id == promptId &&
      driver.session?.prompt?.hintUsed == true;

  Future<void> start() async {
    if (!mounted || (session != null && !driver.requiresNewRound)) return;
    if (storageBusy || driver.busy || driver.hasPending) return;
    final id = ref.read(activeChildProvider);
    final profiles = ref.read(journeyProvider).snapshot?.profiles;
    if (id == null ||
        profiles == null ||
        !profiles.any((profile) => profile.id == id)) {
      setState(() => notice = tr('Choose a learner in Family before starting.',
          'ከመጀመርህ በፊት በቤተሰብ ክፍል ተማሪ ምረጥ።'));
      return;
    }
    if (driver.requiresNewRound) {
      driver.removeListener(_changed);
      driver.dispose();
      _newDriver();
    }
    final candidate =
        MatchingSession(random: Random(), choiceCount: choiceCount);
    await driver.start(
        learnerId: id,
        activity: const LearningActivity(LearningActivityKind.detective),
        plannedItemCount: candidate.length,
        onCommitted: () {
          if (!mounted) return;
          setState(() {
            session = candidate;
            feedback = null;
            pickedGlyph = null;
            notice = null;
          });
        });
  }

  Future<void> answer(
      MatchingSession game, MatchingQuestion question, String glyph) async {
    if (!mounted ||
        !identical(session, game) ||
        !identical(game.question, question) ||
        blocked ||
        game.finished ||
        game.answered ||
        !game.question.choices.contains(glyph)) {
      return;
    }
    final target = game.question.target;
    final position = game.completed + 1;
    await driver.answer(
        promptId: 'slot.$position',
        target: target,
        correct: glyph == target,
        onCommitted: () {
          if (!mounted || !identical(session, game)) return;
          setState(() {
            final outcome = driver.session?.attempts.lastOrNull;
            if (outcome != null &&
                outcome.result.assistance != AssistanceLevel.none) {
              game.hint();
            }
            pickedGlyph = glyph;
            feedback = game.answer(glyph)
                ? tr('Well done!', 'በጣም ጥሩ!')
                : tr('Try again', 'እንደገና ሞክር');
          });
        });
  }

  Future<void> hint(MatchingSession game, MatchingQuestion question) async {
    if (!mounted ||
        !identical(session, game) ||
        !identical(game.question, question) ||
        blocked ||
        game.finished ||
        game.answered ||
        hinted('slot.${game.completed + 1}')) {
      return;
    }
    await driver.hint(
        promptId: 'slot.${game.completed + 1}',
        target: game.question.target,
        onCommitted: () {
          if (!mounted || !identical(session, game)) return;
          setState(() {
            game.hint();
            feedback = tr('Compare each shape carefully with the big letter.',
                'የፊደሎቹን ቅርጽ አወዳድር።');
          });
        });
  }

  void reset(MatchingSession expected) {
    if (!mounted ||
        !identical(session, expected) ||
        storageBusy ||
        driver.busy) {
      return;
    }
    driver.removeListener(_changed);
    driver.dispose();
    _newDriver();
    setState(() {
      session = null;
      feedback = null;
      pickedGlyph = null;
      notice = null;
    });
  }

  @override
  void dispose() {
    driver.removeListener(_changed);
    driver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(journeyProvider.select((state) => state.snapshot));
    ref.listen(journeyProvider.select((state) => state.snapshot),
        (_, snapshot) {
      final id = driver.learnerId;
      if (id != null &&
          snapshot != null &&
          !snapshot.profiles.any((profile) => profile.id == id)) {
        driver.reconcile();
      }
    });
    final busy = ref.watch(learningStorageBusyProvider);
    final removed = learnerRemoved;
    final game = driver.session == null || removed ? null : session;
    return ListView(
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
                            amharic: widget.amharic,
                            storageBusy: busy),
                      if (notice != null)
                        Text(notice!,
                            style: const TextStyle(color: FidelColors.primary)),
                      if (removed)
                        Text(tr(
                            'This learner was removed. Start a new round to continue.',
                            'ይህ ተማሪ ተወግዷል። ለመቀጠል አዲስ ዙር ጀምር።')),
                      if (game != null &&
                          ref.watch(activeChildProvider) != driver.learnerId)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(tr(
                                'This round belongs to Explorer $learnerNumber.',
                                'ይህ ዙር የአሳሽ $learnerNumber ነው።'))),
                      game == null ? _menu(context) : _activity(context, game),
                    ]))),
      ],
    );
  }

  Widget _menu(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Let’s play together!', 'እየተጫወትን እንማር።'),
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(tr('Anbessa has a letter game for you.', 'አብረን እንጫወት።'),
              style: const TextStyle(color: FidelColors.muted)),
          const SizedBox(height: 20),
          Container(
            decoration: BoxDecoration(
                color: FidelColors.paper,
                border: Border.all(color: FidelColors.border),
                borderRadius: BorderRadius.circular(28)),
            clipBehavior: Clip.antiAlias,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 190, child: _DetectiveArt()),
                  Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Fidel Detective', 'ፊደል ፈልግ'),
                              style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 8),
                          Text(tr('Can you find the same letter?',
                              'ተመሳሳይ ፊደል ፈልግ።')),
                          const SizedBox(height: 22),
                          Text(tr('How many letters?', 'ምርጫዎች'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 13)),
                          const SizedBox(height: 10),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final count in [2, 3, 4])
                              ChoiceChip(
                                label:
                                    Text(tr('$count choices', '$count ምርጫዎች')),
                                selected: choiceCount == count,
                                onSelected: storageBusy ||
                                        driver.busy ||
                                        driver.hasPending
                                    ? null
                                    : (_) =>
                                        setState(() => choiceCount = count),
                                showCheckmark: false,
                                selectedColor: FidelColors.lavender,
                                side: BorderSide(
                                    color: choiceCount == count
                                        ? FidelColors.primary
                                        : FidelColors.border),
                              ),
                          ]),
                          const SizedBox(height: 18),
                          SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: storageBusy ||
                                        driver.busy ||
                                        driver.hasPending
                                    ? null
                                    : start,
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                          child: Text(tr('Let’s play', 'እንጫወት'),
                                              textAlign: TextAlign.center)),
                                      const SizedBox(width: 12),
                                      const FidelIcon(FidelIconType.arrow,
                                          size: 20, color: Colors.white),
                                    ]),
                              )),
                          const SizedBox(height: 10),
                          Center(
                              child: Text(
                                  tr('5 matches · take your time', '5 ጥያቄዎች'),
                                  style: const TextStyle(
                                      fontSize: 12, color: FidelColors.muted))),
                        ],
                      )),
                ]),
          ),
          const SizedBox(height: 24),
          Text(tr('Pick another adventure', 'ተጨማሪ ጨዋታዎች'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, constraints) {
            final width = constraints.maxWidth >= 600
                ? (constraints.maxWidth - 16) / 2
                : constraints.maxWidth;
            return Wrap(spacing: 16, runSpacing: 14, children: [
              SizedBox(
                  width: width,
                  child: _ExploreCard(
                    title: tr('Family Train', 'የፊደል ባቡር'),
                    subtitle: tr('Put the seven letters in order.',
                        'ፊደሎቹን በቅደም ተከተል ምረጥ።'),
                    icon: FidelIconType.train,
                    color: FidelColors.peach,
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) =>
                                FamilyTrainScreen(amharic: widget.amharic))),
                  )),
              SizedBox(
                  width: width,
                  child: _ExploreCard(
                    title: tr('My practice', 'የእኔ ልምምድ'),
                    subtitle:
                        tr('A little review, just for you.', 'የፊደል ልምምድ።'),
                    icon: FidelIconType.leaf,
                    color: FidelColors.mint,
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) =>
                                PersonalizedPractice(amharic: widget.amharic))),
                  )),
            ]);
          }),
        ],
      );

  Widget _activity(BuildContext context, MatchingSession game) {
    final question = game.question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed:
                    storageBusy || driver.busy ? null : () => reset(game),
                child: Text(tr('Back to games', 'ወደ ጨዋታ')))),
        const SizedBox(height: 12),
        Text(tr('Fidel Detective', 'ፊደል ፈልግ'),
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 20),
        Semantics(
            label: tr('${game.completed} of ${game.length} matches complete',
                '${game.completed} / ${game.length}'),
            child: Row(children: [
              for (var i = 0; i < game.length; i++)
                Expanded(
                    child: Container(
                        height: 7,
                        margin: EdgeInsets.only(
                            right: i == game.length - 1 ? 0 : 6),
                        decoration: BoxDecoration(
                            color: i < game.completed
                                ? FidelColors.primary
                                : FidelColors.border,
                            borderRadius: BorderRadius.circular(8)))),
            ])),
        const SizedBox(height: 10),
        Text('${game.completed} / ${game.length}',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, color: FidelColors.muted)),
        const SizedBox(height: 20),
        if (game.finished)
          _completion(context, game)
        else ...[
          Text(tr('Find this letter', 'ይህን ፊደል ፈልግ'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Semantics(
              label: tr('Target letter: ${question.target}',
                  'የሚፈለገው ፊደል፦ ${question.target}'),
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
                      key: ValueKey(game.question),
                      padding: const EdgeInsets.all(16),
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(game.question.target,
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
              children: [
                for (final glyph in game.question.choices)
                  DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: game.answered
                            ? []
                            : [
                                BoxShadow(
                                  color: FidelColors.primary
                                      .withValues(alpha: .18),
                                  offset: const Offset(0, 5),
                                )
                              ],
                      ),
                      child: SizedBox(
                          width: 92,
                          height: 94,
                          child: OutlinedButton(
                            onPressed: game.answered || blocked
                                ? null
                                : () => answer(game, question, glyph),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              disabledForegroundColor: FidelColors.primary,
                              backgroundColor: pickedGlyph == glyph
                                  ? (game.answered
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
                          ))),
              ]),
          const SizedBox(height: 18),
          GameEvidenceStatus(
              driver: driver,
              amharic: widget.amharic,
              storageBusy: ref.watch(learningStorageBusyProvider)),
          if (feedback != null)
            Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color:
                          game.answered ? FidelColors.mint : FidelColors.peach,
                      borderRadius: BorderRadius.circular(18)),
                  child: Text(feedback!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: FidelColors.primary)),
                )),
          const SizedBox(height: 12),
          if (game.answered)
            FilledButton(
                onPressed: blocked
                    ? null
                    : () {
                        if (!mounted ||
                            !identical(session, game) ||
                            !identical(game.question, question) ||
                            blocked ||
                            !game.answered ||
                            game.finished) {
                          return;
                        }
                        setState(() {
                          game.next();
                          feedback = null;
                          pickedGlyph = null;
                        });
                      },
                child: Text(tr('Next', 'ቀጣይ')))
          else
            Center(
                child: TextButton.icon(
              icon: const FidelIcon(FidelIconType.spark,
                  size: 18, color: FidelColors.primary),
              onPressed: blocked || hinted('slot.${game.completed + 1}')
                  ? null
                  : () => hint(game, question),
              label: Text(tr('Hint', 'ፍንጭ')),
            )),
        ],
      ],
    );
  }

  Widget _completion(BuildContext context, MatchingSession game) =>
      CelebrationFrame(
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
              child: Text(tr('Great work!', 'በጣም ጥሩ!'),
                  style: Theme.of(context).textTheme.headlineMedium)),
          const SizedBox(height: 8),
          Text(tr('You finished all ${game.length} matches.', 'ተጠናቋል!'),
              textAlign: TextAlign.center),
          const SizedBox(height: 20),
          Text(
              tr('Independent matches: ${game.independentCorrect}',
                  'ያለ እገዛ: ${game.independentCorrect}'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: FidelColors.primary)),
          const SizedBox(height: 24),
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: blocked ? null : () => reset(game),
                  child: Text(tr('Play again', 'እንደገና ተጫወት')))),
        ]),
      ));
}

class _ExploreCard extends StatelessWidget {
  const _ExploreCard(
      {required this.title,
      required this.subtitle,
      required this.icon,
      required this.color,
      required this.onTap});
  final String title, subtitle;
  final FidelIconType icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: FidelColors.paper,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: FidelColors.border)),
            child: Row(children: [
              Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: color, borderRadius: BorderRadius.circular(18)),
                  child: FidelIcon(icon, size: 28, color: FidelColors.primary)),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 17)),
                    const SizedBox(height: 5),
                    Text(subtitle,
                        style: const TextStyle(
                            color: FidelColors.muted, fontSize: 13)),
                  ])),
            ]),
          ),
        ),
      );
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
