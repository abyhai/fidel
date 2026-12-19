import 'package:flutter/material.dart';

import '../../core/design/fidel_theme.dart';
import '../../core/games/life_play.dart';

IconData kindnessThemeIcon(KindnessTheme theme) => switch (theme) {
      KindnessTheme.feelings => Icons.sentiment_satisfied_alt,
      KindnessTheme.tidy => Icons.shopping_basket,
      KindnessTheme.turns => Icons.swap_horiz,
      KindnessTheme.boundaries => Icons.pan_tool,
      KindnessTheme.inclusion => Icons.group_add,
      KindnessTheme.repair => Icons.handshake,
    };

/// Lightweight offline illustrations with no required animation or network.
/// The surrounding localized scene and consequence supply all semantics.
class KindnessSceneArt extends StatelessWidget {
  const KindnessSceneArt({
    super.key,
    required this.theme,
    required this.feedback,
    this.feeling,
  });
  final KindnessTheme theme;
  final LifeFeedback feedback;
  final LifeItem? feeling;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: 280,
          height: 104,
          child: CustomPaint(
            painter: _GardenScenePainter(theme, feedback, feeling),
          ),
        ),
      );
}

class _GardenScenePainter extends CustomPainter {
  const _GardenScenePainter(this.theme, this.feedback, this.feeling);
  final KindnessTheme theme;
  final LifeFeedback feedback;
  final LifeItem? feeling;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 280, size.height / 104);
    final paint = Paint()..isAntiAlias = true;
    void fillRect(Rect rect, Color color, double radius) {
      paint.color = color;
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(radius)), paint);
    }

    void circle(double x, double y, double radius, Color color) {
      paint.color = color;
      canvas.drawCircle(Offset(x, y), radius, paint);
    }

    fillRect(const Rect.fromLTWH(0, 0, 280, 104), FidelColors.sky, 22);
    fillRect(const Rect.fromLTWH(0, 77, 280, 27), FidelColors.mint, 12);
    circle(248, 20, 12, FidelColors.sunbeam);
    for (final x in [16.0, 32.0, 250.0, 265.0]) {
      _flower(canvas, Offset(x, 83), 0.55, true);
    }

    void person(double x, Color shirt, Color skin, double mouthCurve) {
      fillRect(Rect.fromLTWH(x - 15, 52, 30, 28), shirt, 11);
      circle(x, 38, 20, FidelColors.forest);
      circle(x, 43, 17, skin);
      circle(x - 6, 40, 1.8, FidelColors.forest);
      circle(x + 6, 40, 1.8, FidelColors.forest);
      final mouth = Paint()
        ..color = FidelColors.forest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      final path = Path()..moveTo(x - 6, 48);
      path.quadraticBezierTo(x, mouthCurve, x + 6, 48);
      canvas.drawPath(path, mouth);
    }

    // Depict only the stated feeling, not an assumed emotion caused by an answer.
    final mouthCurve = switch (feeling) {
      LifeItem.happy => 56.0,
      LifeItem.sad => 40.0,
      _ => 48.0,
    };
    person(70, const Color(0xff8b7dde), const Color(0xffa96542), mouthCurve);
    person(210, const Color(0xffefac5b), const Color(0xffbc815b), 48);

    final glyph = kindnessThemeIcon(theme);
    final icon = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(glyph.codePoint),
        style: TextStyle(
          fontFamily: glyph.fontFamily,
          package: glyph.fontPackage,
          color: FidelColors.forest,
          fontSize: 32,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final propColor =
        feedback == LifeFeedback.correct ? FidelColors.sunbeam : Colors.white;
    fillRect(const Rect.fromLTWH(115, 24, 50, 50), propColor, 14);
    icon.paint(canvas, Offset(140 - icon.width / 2, 49 - icon.height / 2));
    icon.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GardenScenePainter oldDelegate) =>
      theme != oldDelegate.theme ||
      feedback != oldDelegate.feedback ||
      feeling != oldDelegate.feeling;
}

void _flower(Canvas canvas, Offset center, double scale, bool earned) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(scale);
  final paint = Paint()
    ..color = earned ? FidelColors.forest : const Color(0xffb1c5ba)
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(const Offset(0, 1), const Offset(0, 15), paint);
  paint.color = earned ? const Color(0xffeaa4d3) : const Color(0xffd4e3dd);
  for (final point in const [
    Offset(-6, -4),
    Offset(6, -4),
    Offset(0, -10),
    Offset(-5, 5),
    Offset(5, 5),
  ]) {
    canvas.drawCircle(point, 5, paint);
  }
  paint.color = earned ? const Color(0xffffd66d) : const Color(0xffb1c5ba);
  canvas.drawCircle(Offset.zero, 4, paint);
  canvas.restore();
}

/// Nine non-interactive flowers, derived only from acknowledged saved flags.
class LifeGardenFlowers extends StatelessWidget {
  const LifeGardenFlowers({super.key, required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (var index = 0; index < 9; index++)
              CustomPaint(
                size: const Size(30, 38),
                painter: _FlowerPainter(index < count),
              ),
          ],
        ),
      );
}

class _FlowerPainter extends CustomPainter {
  const _FlowerPainter(this.earned);
  final bool earned;

  @override
  void paint(Canvas canvas, Size size) =>
      _flower(canvas, Offset(size.width / 2, 16), 1, earned);

  @override
  bool shouldRepaint(covariant _FlowerPainter oldDelegate) =>
      earned != oldDelegate.earned;
}
