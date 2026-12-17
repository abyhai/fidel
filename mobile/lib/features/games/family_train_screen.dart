import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/games/family_train.dart';

class FamilyTrainScreen extends StatefulWidget {
  const FamilyTrainScreen({super.key, required this.amharic});
  final bool amharic;

  @override
  State<FamilyTrainScreen> createState() => _FamilyTrainScreenState();
}

class _FamilyTrainScreenState extends State<FamilyTrainScreen> {
  FamilyTrain game = FamilyTrain(Random());
  String? feedback;
  String? picked;
  bool? correct;
  String tr(String en, String am) => widget.amharic ? am : en;

  @override
  Widget build(BuildContext context) => Scaffold(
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
                    style:
                        const TextStyle(color: FidelColors.muted, height: 1.5)),
                const SizedBox(height: 22),
                Container(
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
                                  for (var i = 0; i < game.orders.length; i++)
                                    _TrainCar(
                                        order: i + 1,
                                        glyph: i < game.position
                                            ? game.orders[i]
                                            : null,
                                        active: i == game.position,
                                        amharic: widget.amharic),
                                ]),
                            const SizedBox(height: 18),
                            Semantics(
                                label: tr(
                                    '${game.position} of 7 letters placed',
                                    '${game.position} / 7'),
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                        value: game.position / 7,
                                        minHeight: 7,
                                        color: FidelColors.primary,
                                        backgroundColor: FidelColors.border))),
                            const SizedBox(height: 8),
                            Text('${game.position} / 7',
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
                if (!game.finished) ...[
                  Text(tr('Which letter comes next?', 'ቀጣዩን ፊደል ምረጥ'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 18),
                  Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final glyph in game.choices)
                          SizedBox(
                              width: 80,
                              height: 84,
                              child: OutlinedButton(
                                onPressed: game.orders
                                        .take(game.position)
                                        .contains(glyph)
                                    ? null
                                    : () => setState(() {
                                          picked = glyph;
                                          correct = game.answer(glyph);
                                          feedback = correct!
                                              ? tr('Well done!', 'በጣም ጥሩ!')
                                              : tr('Try again', 'እንደገና ሞክር');
                                        }),
                                style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.all(12),
                                    backgroundColor: picked == glyph
                                        ? (correct == true
                                            ? FidelColors.mint
                                            : FidelColors.peach)
                                        : FidelColors.lavender,
                                    disabledBackgroundColor: FidelColors.mint,
                                    disabledForegroundColor: FidelColors.primary
                                        .withValues(alpha: .45),
                                    side: BorderSide(
                                        color: picked == glyph
                                            ? FidelColors.primary
                                            : FidelColors.border,
                                        width: picked == glyph ? 2 : 1),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(22))),
                                child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(glyph,
                                        style: const TextStyle(fontSize: 38))),
                              )),
                      ]),
                  const SizedBox(height: 16),
                  if (feedback != null) _feedback(),
                  Center(
                      child: TextButton.icon(
                          icon: const FidelIcon(FidelIconType.spark,
                              size: 18, color: FidelColors.primary),
                          onPressed: () => setState(() {
                                game.hint();
                                correct = null;
                                picked = null;
                                feedback = tr('Next letter: ${game.target}',
                                    'ቀጣይ ፊደል: ${game.target}');
                              }),
                          label: Text(tr('Hint', 'ፍንጭ')))),
                ] else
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
                            tr('Retries: ${game.mistakes}',
                                'ድጋሚ ሙከራ: ${game.mistakes}'),
                            style: const TextStyle(
                                fontSize: 13, color: FidelColors.muted)),
                        const SizedBox(height: 20),
                        SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                                onPressed: () => setState(() {
                                      game = FamilyTrain(Random());
                                      feedback = null;
                                      picked = null;
                                      correct = null;
                                    }),
                                child: Text(tr('Play again', 'እንደገና ተጫወት')))),
                      ])),
              ]),
        ))),
      );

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
