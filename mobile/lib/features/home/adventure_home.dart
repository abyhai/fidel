import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/progress/adaptive_plan.dart';
import '../games/personalized_practice.dart';
import '../../core/design/celebration_frame.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_scene.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/localization/fidel_strings.dart';
import '../adventure/adventure_screen.dart';
import '../../core/games/life_play.dart';
import '../games/life_world_shortcuts.dart';

class AdventureHome extends StatefulWidget {
  const AdventureHome(
      {super.key,
      required this.strings,
      required this.onSelect,
      this.companion,
      this.onCompanionSelected,
      this.recommendation,
      this.onRetryRecommendation,
      this.onOpenLifeWorld,
      this.lifeWorldsEnabled = true});
  final FidelStrings strings;
  final ValueChanged<int> onSelect;
  final FidelMascot? companion;
  final ValueChanged<FidelMascot>? onCompanionSelected;
  final AsyncValue<HomeRecommendation?>? recommendation;
  final VoidCallback? onRetryRecommendation;
  final void Function(BuildContext, LifeWorld)? onOpenLifeWorld;
  final bool lifeWorldsEnabled;

  @override
  State<AdventureHome> createState() => _AdventureHomeState();
}

class _AdventureHomeState extends State<AdventureHome> {
  FidelMascot localGuide = FidelMascot.buna;
  FidelMascot get guide => widget.companion ?? localGuide;
  int highFives = 0;
  @override
  void didUpdateWidget(covariant AdventureHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.companion != widget.companion) highFives = 0;
  }

  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(widget.strings.amharic).message(key, args);
  String friendName(FidelMascot friend) => switch (friend) {
        FidelMascot.buna => tr('s_ce08e5b34c2b'),
        FidelMascot.tera => tr('s_b6f0443f1d91'),
        FidelMascot.anbessa => tr('s_7659962eadeb'),
      };

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(16) > 21;
        final wide = constraints.maxWidth >= 720 && !largeText;
        final padding = constraints.maxWidth >= 1000
            ? 36.0
            : constraints.maxWidth >= 600
                ? 26.0
                : 16.0;
        return ListView(
          key: const PageStorageKey('adventure-home'),
          padding: EdgeInsets.fromLTRB(padding, wide ? 26 : 16, padding, 32),
          children: [
            if (widget.onOpenLifeWorld != null) ...[
              LifeWorldShortcuts(
                  amharic: widget.strings.amharic,
                  onOpen: widget.lifeWorldsEnabled
                      ? (world) => widget.onOpenLifeWorld!(context, world)
                      : null),
              const SizedBox(height: 16),
            ],
            _hero(context, wide),
            const SizedBox(height: 24),
            Row(children: [
              const FidelIcon(FidelIconType.spark,
                  color: FidelColors.primary, size: 26),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(tr('s_df5f6cfe25b1'),
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontSize: 25))),
            ]),
            const SizedBox(height: 16),
            LayoutBuilder(builder: (context, box) {
              final columns = largeText || box.maxWidth < 300
                  ? 1
                  : box.maxWidth >= 1000
                      ? 4
                      : 2;
              final width = (box.maxWidth - (columns - 1) * 14) / columns;
              return Wrap(spacing: 14, runSpacing: 16, children: [
                SizedBox(
                    width: width,
                    child: _WorldCard(
                      key: const ValueKey('home-world-letters'),
                      title: tr('s_25749f51b5f7'),
                      worldName: tr('s_31c8e8df06e5'),
                      world: FidelWorld.mountain,
                      mascot: FidelMascot.tera,
                      color: FidelColors.sky,
                      onTap: () => widget.onSelect(1),
                    )),
                SizedBox(
                    width: width,
                    child: _WorldCard(
                      key: const ValueKey('home-world-games'),
                      title: tr('s_0e8aba9a1286'),
                      worldName: tr('s_90a83720e891'),
                      world: FidelWorld.market,
                      mascot: FidelMascot.anbessa,
                      color: FidelColors.sunbeam,
                      onTap: () => widget.onSelect(2),
                    )),
                SizedBox(
                    width: width,
                    child: _WorldCard(
                      key: const ValueKey('home-world-words'),
                      title: tr('s_1a2016cbdb4f'),
                      worldName: tr('s_80cfddcbc917'),
                      world: FidelWorld.forest,
                      mascot: FidelMascot.buna,
                      color: FidelColors.lavender,
                      onTap: () => widget.onSelect(3),
                    )),
                SizedBox(
                    width: width,
                    child: _WorldCard(
                      key: const ValueKey('home-world-treasure'),
                      title: tr('s_acb3e0c354de'),
                      worldName: tr('s_6e8bb117b1b1'),
                      world: FidelWorld.island,
                      mascot: guide,
                      color: FidelColors.mint,
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => AdventureScreen(
                                  amharic: widget.strings.amharic))),
                    )),
              ]);
            }),
            if (widget.recommendation != null) ...[
              const SizedBox(height: 26),
              LayoutBuilder(builder: (context, box) {
                final practice = _nextActivity(context);
                final trail = AdventureEntry(amharic: widget.strings.amharic);
                return box.maxWidth >= 720 && !largeText
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Expanded(child: practice),
                            const SizedBox(width: 16),
                            Expanded(child: trail),
                          ])
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            practice,
                            const SizedBox(height: 16),
                            trail,
                          ]);
              }),
            ],
            const SizedBox(height: 26),
            _guideCard(context),
            const SizedBox(height: 22),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const FidelIcon(FidelIconType.heart,
                  color: FidelColors.primary, size: 18),
              const SizedBox(width: 8),
              Flexible(
                  child: Text(tr('s_bdf34f73a496'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: FidelColors.muted, fontSize: 12))),
            ]),
          ],
        );
      });

  Widget _nextActivity(BuildContext context) => Container(
      key: const ValueKey('daily-matching-card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: FidelColors.mint, borderRadius: BorderRadius.circular(24)),
      child: widget.recommendation!.when(
          loading: () => Text(tr('s_8d32fd4bd1e2')),
          error: (_, __) =>
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('s_065059b7437e')),
                TextButton(
                    onPressed: widget.onRetryRecommendation,
                    child: Text(tr('s_517826a5aef0'))),
              ]),
          data: (next) => next == null
              ? const SizedBox.shrink()
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                      next.dueCount > 0
                          ? tr('s_ba3a55be45a7')
                          : tr('s_4dca2ab8e219'),
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(next.report.attempts == 0
                      ? tr('s_75c41f9fc298')
                      : widget.strings.matchingSummary(
                          next.report.attempts, next.dueCount)),
                  const SizedBox(height: 14),
                  if (next.plan != null)
                    Text(tr('s_6b920486289f', [
                      next.plan!.recommendations.length,
                      next.plan!.recommendations
                          .where((r) => r.reason != AdaptiveReason.newTarget)
                          .length
                    ])),
                  FilledButton.icon(
                      onPressed: () async {
                        await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => PersonalizedPractice(
                                    amharic: widget.strings.amharic)));
                        if (context.mounted) {
                          widget.onRetryRecommendation?.call();
                        }
                      },
                      icon: const FidelIcon(FidelIconType.play,
                          color: Colors.white),
                      label: Text(tr('s_31b4643c90f5'))),
                ])));

  Widget _hero(BuildContext context, bool wide) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: FidelColors.sky,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFFB9DDF9)),
            boxShadow: const [
              BoxShadow(color: Color(0xFFB9DDF9), offset: Offset(0, 5))
            ]),
        child: Padding(
            padding: EdgeInsets.all(wide ? 30 : 18),
            child: wide
                ? Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(tr('s_c0b7348987ba'),
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: FidelColors.primary)),
                          const SizedBox(height: 12),
                          Text(tr('s_ff842f34e2c9'),
                              style: Theme.of(context)
                                  .textTheme
                                  .displaySmall
                                  ?.copyWith(fontSize: 46)),
                          const SizedBox(height: 16),
                          _greeting(),
                          const SizedBox(height: 20),
                          _exploreButton(),
                        ])),
                    const SizedBox(width: 24),
                    Expanded(child: _friendStage(large: true)),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        if (MediaQuery.textScalerOf(context).scale(16) > 21)
                          Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(tr('s_de6fea46c092'),
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: FidelColors.primary)),
                                const SizedBox(height: 8),
                                Text(tr('s_ff842f34e2c9'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium),
                                _friendStage(large: false),
                              ])
                        else
                          Row(children: [
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(tr('s_de6fea46c092'),
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: FidelColors.primary)),
                                  const SizedBox(height: 8),
                                  Text(tr('s_ff842f34e2c9'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(fontSize: 30)),
                                ])),
                            const SizedBox(width: 8),
                            SizedBox(
                                width: MediaQuery.sizeOf(context).width < 360
                                    ? 106
                                    : 136,
                                child: _friendStage(large: false)),
                          ]),
                        const SizedBox(height: 12),
                        _greeting(),
                        const SizedBox(height: 14),
                        _exploreButton(),
                      ])),
      );

  Widget _greeting() => Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
            color: FidelColors.paper, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          FidelIcon(highFives > 0 ? FidelIconType.heart : FidelIconType.spark,
              size: 22, color: FidelColors.primary),
          const SizedBox(width: 10),
          Expanded(
              child: Text(
                  highFives > 0
                      ? tr('s_31ef3b67cc25')
                      : tr('s_6089624a840b', [friendName(guide)]),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700))),
        ]),
      ));

  Widget _exploreButton() => DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(color: Color(0xFF4333A0), offset: Offset(0, 4))
            ]),
        child: FilledButton(
            onPressed: () => widget.onSelect(1),
            child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const FidelIcon(FidelIconType.play,
                      color: Colors.white, size: 24),
                  const SizedBox(width: 12),
                  Flexible(
                      child: Text(widget.strings.explore,
                          style: const TextStyle(fontSize: 17))),
                  const SizedBox(width: 12),
                  const FidelIcon(FidelIconType.arrow,
                      color: Colors.white, size: 21),
                ])),
      );

  Widget _friendStage({required bool large}) =>
      LayoutBuilder(builder: (context, box) {
        final diameter = math.min(box.maxWidth - 8, large ? 234.0 : 130.0);
        return SizedBox(
            height: large ? 292 : 154,
            child: Stack(alignment: Alignment.center, children: [
              if (large)
                Positioned.fill(
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: const FidelScene())),
              Positioned(
                  left: 1,
                  top: 10,
                  child: Transform.rotate(
                      angle: -.2,
                      child: const FidelIcon(FidelIconType.spark,
                          size: 27, color: FidelColors.gold))),
              Positioned(
                  right: 2,
                  bottom: large ? 18 : 4,
                  child: const FidelIcon(FidelIconType.heart,
                      size: 22, color: FidelColors.purple)),
              TweenAnimationBuilder<double>(
                key: ValueKey('${guide.name}-$highFives'),
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 560),
                builder: (context, value, child) => Transform.translate(
                    offset: Offset(0,
                        -math.sin(value * math.pi) * (highFives > 0 ? 10 : 0)),
                    child: Transform.rotate(
                        angle: math.sin(value * math.pi * 2) *
                            (highFives > 0 ? .035 : 0),
                        child: child)),
                child: CelebrationFrame(
                    key: ValueKey(highFives),
                    celebrate: highFives > 0,
                    child: Tooltip(
                      message: tr('s_311398a08e5a', [friendName(guide)]),
                      child: Semantics(
                          button: true,
                          label: tr('s_311398a08e5a', [friendName(guide)]),
                          child: Material(
                            color: const Color(0xFFFFF1D9),
                            shape: const CircleBorder(
                                side:
                                    BorderSide(color: Colors.white, width: 5)),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                                onTap: () => setState(() => highFives++),
                                child: ExcludeSemantics(
                                    child: MascotImage(
                                        mascot: guide,
                                        size: diameter,
                                        fit: large
                                            ? BoxFit.contain
                                            : BoxFit.cover,
                                        alignment: Alignment.topCenter))),
                          )),
                    )),
              ),
              if (large)
                Positioned(
                    right: 18,
                    top: 8,
                    child: Transform.rotate(
                        angle: .15,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 5),
                          decoration: BoxDecoration(
                              color: FidelColors.gold,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: const [
                                BoxShadow(
                                    color: Color(0xFFEDBA43),
                                    offset: Offset(0, 4))
                              ]),
                          child: const Text('ሀ',
                              style: TextStyle(
                                  fontSize: 36,
                                  fontFamily: 'NotoSansEthiopic',
                                  color: FidelColors.primary)),
                        ))),
            ]));
      });

  Widget _guideCard(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: FidelColors.paper,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: FidelColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('s_34680ab1e7f6'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          LayoutBuilder(
              builder: (context, box) =>
                  Wrap(spacing: 10, runSpacing: 12, children: [
                    for (final friend in FidelMascot.values)
                      SizedBox(
                          width: (box.maxWidth - 20) / 3,
                          child: Semantics(
                              selected: guide == friend,
                              button: true,
                              child: Material(
                                color: guide == friend
                                    ? FidelColors.lavender
                                    : FidelColors.cream,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(22),
                                    side: BorderSide(
                                        color: guide == friend
                                            ? FidelColors.primary
                                            : FidelColors.border,
                                        width: guide == friend ? 2 : 1)),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                    onTap: widget.companion != null
                                        ? widget.onCompanionSelected == null
                                            ? null
                                            : () => widget
                                                .onCompanionSelected!(friend)
                                        : () => setState(() {
                                              localGuide = friend;
                                              highFives = 0;
                                            }),
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 12),
                                        child: Column(children: [
                                          ExcludeSemantics(
                                              child: ClipOval(
                                                  child: MascotImage(
                                                      mascot: friend,
                                                      size: math.min(
                                                          (box.maxWidth - 50) /
                                                              3,
                                                          76),
                                                      fit: BoxFit.cover,
                                                      alignment: Alignment
                                                          .topCenter))),
                                          const SizedBox(height: 8),
                                          Text(friendName(friend),
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 14)),
                                        ]))),
                              ))),
                  ])),
          const SizedBox(height: 14),
          Semantics(
              liveRegion: true,
              child: Text(
                  switch (guide) {
                    FidelMascot.buna => tr('s_6c5a8a5b2e5e'),
                    FidelMascot.tera => tr('s_f321bca23fd6'),
                    FidelMascot.anbessa => tr('s_8b6b99c8bacc'),
                  },
                  style: const TextStyle(
                      fontSize: 14,
                      color: FidelColors.muted,
                      fontWeight: FontWeight.w700))),
        ]),
      );
}

class _WorldCard extends StatefulWidget {
  const _WorldCard(
      {super.key,
      required this.title,
      required this.worldName,
      required this.world,
      required this.mascot,
      required this.color,
      required this.onTap});
  final String title, worldName;
  final FidelWorld world;
  final FidelMascot mascot;
  final Color color;
  final VoidCallback onTap;
  @override
  State<_WorldCard> createState() => _WorldCardState();
}

class _WorldCardState extends State<_WorldCard> {
  bool hovered = false;
  bool pressed = false;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 140),
        transform: Matrix4.translationValues(
            0,
            pressed
                ? 3
                : hovered
                    ? -3
                    : 0,
            0),
        decoration:
            BoxDecoration(borderRadius: BorderRadius.circular(26), boxShadow: [
          BoxShadow(
              color: Color.alphaBlend(
                  widget.color.withValues(alpha: .7), const Color(0xFFB8AFE5)),
              offset: Offset(0, pressed ? 2 : 6))
        ]),
        child: Material(
          color: widget.color,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
              side: const BorderSide(color: Colors.white, width: 2)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
              onTap: widget.onTap,
              onHover: (value) => setState(() => hovered = value),
              onHighlightChanged: (value) => setState(() => pressed = value),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                        height: 118,
                        child: Stack(children: [
                          Positioned.fill(
                              child: FidelScene(world: widget.world)),
                          Positioned(
                              right: 10,
                              bottom: 5,
                              child: ExcludeSemantics(
                                  child: Container(
                                decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.fromBorderSide(BorderSide(
                                        color: Colors.white, width: 3))),
                                child: ClipOval(
                                    child: MascotImage(
                                        mascot: widget.mascot,
                                        size: 66,
                                        fit: BoxFit.cover,
                                        alignment: Alignment.topCenter)),
                              ))),
                        ])),
                    Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 15),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontSize: 23)),
                              const SizedBox(height: 4),
                              Text(widget.worldName,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: FidelColors.muted)),
                              const SizedBox(height: 12),
                              const Align(
                                  alignment: Alignment.centerRight,
                                  child: CircleAvatar(
                                      radius: 17,
                                      backgroundColor: Colors.white,
                                      child: FidelIcon(FidelIconType.arrow,
                                          size: 20,
                                          color: FidelColors.primary))),
                            ])),
                  ])),
        ),
      );
}
