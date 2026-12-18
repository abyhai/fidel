import 'package:flutter/material.dart';
import 'fidel_theme.dart';

enum FidelWorld { mountain, market, forest, island }

/// Original cut-paper landscapes inspired by the Ethiopian highlands.
/// Pure vector artwork stays crisp and works without a network connection.
class FidelScene extends StatelessWidget {
  const FidelScene({super.key, this.world = FidelWorld.mountain});
  final FidelWorld world;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(painter: _ScenePainter(world), size: Size.infinite),
      );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.world);
  final FidelWorld world;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 440, size.height / 290);
    final paint = Paint();
    void shape(Path path, Color color) => canvas.drawPath(
        path,
        paint
          ..color = color
          ..style = PaintingStyle.fill);
    void oval(Rect rect, Color color) => canvas.drawOval(
        rect,
        paint
          ..color = color
          ..style = PaintingStyle.fill);
    void line(Offset a, Offset b, Color color, double width) => canvas.drawLine(
        a,
        b,
        paint
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round);
    void tile(String glyph, double x, double y, Color color, double angle) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(-28, -34, 56, 68), const Radius.circular(15)),
          paint..color = const Color(0x165B45C8));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(-28, -38, 56, 68), const Radius.circular(15)),
          paint..color = color);
      final text = TextPainter(
          text: TextSpan(
              text: glyph,
              style: const TextStyle(
                  fontFamily: 'NotoSansEthiopic',
                  fontSize: 37,
                  height: 1.15,
                  color: FidelColors.primary)),
          textDirection: TextDirection.ltr)
        ..layout();
      text.paint(canvas, Offset(-text.width / 2, -text.height / 2 - 4));
      canvas.restore();
    }

    void tree(double x, double y, double scale) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(scale);
      line(
          const Offset(0, 0), const Offset(0, -71), const Color(0xFF3B8075), 7);
      line(const Offset(0, -43), const Offset(-22, -65),
          const Color(0xFF3B8075), 5);
      line(const Offset(0, -50), const Offset(23, -72), const Color(0xFF3B8075),
          5);
      oval(const Rect.fromLTWH(-53, -92, 106, 31), const Color(0xFF239E7D));
      oval(const Rect.fromLTWH(-36, -104, 76, 33), const Color(0xFF40B98B));
      canvas.restore();
    }

    canvas.drawRect(
        const Rect.fromLTWH(0, 0, 440, 290),
        paint
          ..color = switch (world) {
            FidelWorld.mountain => FidelColors.sky,
            FidelWorld.market => FidelColors.peach,
            FidelWorld.forest => FidelColors.lavender,
            FidelWorld.island => FidelColors.sky
          });
    oval(const Rect.fromLTWH(300, 24, 75, 75), FidelColors.gold);
    // Soft clouds, each built from a single organic silhouette.
    shape(
        Path()
          ..moveTo(39, 54)
          ..cubicTo(40, 39, 63, 36, 71, 47)
          ..cubicTo(81, 30, 109, 41, 108, 55)
          ..cubicTo(127, 53, 131, 70, 116, 71)
          ..lineTo(38, 71)
          ..cubicTo(22, 70, 22, 56, 39, 54),
        FidelColors.paper);
    shape(
        Path()
          ..moveTo(233, 100)
          ..cubicTo(238, 88, 256, 88, 261, 99)
          ..cubicTo(277, 90, 292, 102, 285, 111)
          ..lineTo(231, 111)
          ..cubicTo(220, 110, 220, 101, 233, 100),
        FidelColors.paper);
    shape(
        Path()
          ..moveTo(0, 207)
          ..lineTo(93, 83)
          ..quadraticBezierTo(101, 73, 110, 85)
          ..lineTo(180, 166)
          ..lineTo(235, 109)
          ..quadraticBezierTo(242, 103, 249, 111)
          ..lineTo(346, 218)
          ..close(),
        const Color(0xFFADB4F1));
    shape(
        Path()
          ..moveTo(0, 211)
          ..lineTo(102, 84)
          ..lineTo(104, 153)
          ..lineTo(138, 178)
          ..lineTo(165, 210)
          ..close(),
        const Color(0xFF8D96DF));
    shape(
        Path()
          ..moveTo(0, 213)
          ..quadraticBezierTo(104, 162, 214, 209)
          ..quadraticBezierTo(320, 154, 440, 198)
          ..lineTo(440, 290)
          ..lineTo(0, 290)
          ..close(),
        const Color(0xFFB6EDC9));
    shape(
        Path()
          ..moveTo(0, 270)
          ..quadraticBezierTo(126, 192, 244, 249)
          ..quadraticBezierTo(326, 277, 440, 219)
          ..lineTo(440, 290)
          ..lineTo(0, 290)
          ..close(),
        FidelColors.green);
    // The winding trail ties the three worlds together.
    shape(
        Path()
          ..moveTo(169, 290)
          ..cubicTo(240, 244, 256, 245, 222, 229)
          ..cubicTo(208, 221, 187, 218, 212, 203)
          ..lineTo(224, 205)
          ..cubicTo(204, 219, 225, 216, 245, 227)
          ..cubicTo(287, 251, 241, 270, 219, 290)
          ..close(),
        FidelColors.sunbeam);
    switch (world) {
      case FidelWorld.island:
        // Original imagined island: mint water, a sunshine shore and a small
        // open keepsake chest. No purchasable or randomly awarded contents.
        shape(
            Path()
              ..moveTo(0, 170)
              ..quadraticBezierTo(110, 147, 220, 176)
              ..quadraticBezierTo(330, 196, 440, 163)
              ..lineTo(440, 290)
              ..lineTo(0, 290)
              ..close(),
            FidelColors.sky);
        oval(const Rect.fromLTWH(70, 180, 300, 90), FidelColors.sunbeam);
        oval(const Rect.fromLTWH(95, 180, 250, 55), FidelColors.mint);
        tree(115, 216, .75);
        canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(204, 174, 96, 64),
                const Radius.circular(12)),
            paint..color = FidelColors.gold);
        canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(198, 143, 108, 38),
                const Radius.circular(12)),
            paint..color = FidelColors.coral);
        canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(244, 173, 16, 28),
                const Radius.circular(5)),
            paint..color = FidelColors.primary);
        line(const Offset(180, 222), const Offset(191, 222), FidelColors.paper,
            4);
        line(const Offset(321, 239), const Offset(352, 239), FidelColors.paper,
            4);
        line(
            const Offset(241, 121), const Offset(241, 98), FidelColors.gold, 5);
        line(const Offset(229, 110), const Offset(253, 110), FidelColors.gold,
            5);
      case FidelWorld.mountain:
        tree(365, 219, 1.0);
        tree(29, 237, .55);
        tile('ሀ', 150, 179, FidelColors.pink, -.12);
        tile('ለ', 217, 155, FidelColors.gold, .12);
        tile('መ', 282, 194, FidelColors.lavender, -.06);
      case FidelWorld.market:
        canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(113, 142, 204, 106),
                const Radius.circular(9)),
            paint..color = const Color(0xFFFFD387));
        canvas.drawRect(const Rect.fromLTWH(134, 170, 162, 58),
            paint..color = const Color(0xFF7871B5));
        shape(
            Path()
              ..moveTo(96, 146)
              ..lineTo(130, 106)
              ..lineTo(302, 106)
              ..lineTo(336, 146)
              ..close(),
            FidelColors.coral);
        for (var i = 0; i < 6; i++) {
          canvas.drawRect(Rect.fromLTWH(100 + i * 39, 146, 34, 15),
              paint..color = i.isEven ? FidelColors.paper : FidelColors.coral);
        }
        oval(const Rect.fromLTWH(151, 198, 30, 23), FidelColors.gold);
        oval(const Rect.fromLTWH(187, 196, 25, 25), FidelColors.coral);
        oval(const Rect.fromLTWH(249, 198, 30, 23), FidelColors.gold);
        line(const Offset(129, 233), const Offset(309, 233),
            const Color(0xFFD98D68), 9);
        tree(378, 228, .7);
        tile('በ', 69, 220, FidelColors.lavender, -.1);
      case FidelWorld.forest:
        tree(75, 232, 1.1);
        tree(355, 223, 1.3);
        tree(286, 193, .7);
        tree(25, 194, .55);
        shape(
            Path()
              ..moveTo(151, 218)
              ..quadraticBezierTo(185, 200, 216, 219)
              ..quadraticBezierTo(247, 201, 277, 216)
              ..lineTo(271, 265)
              ..quadraticBezierTo(241, 250, 216, 266)
              ..quadraticBezierTo(183, 249, 156, 264)
              ..close(),
            FidelColors.paper);
        line(const Offset(216, 220), const Offset(216, 266),
            const Color(0xFFB9A8E6), 2);
        line(const Offset(170, 229), const Offset(201, 235),
            const Color(0xFFB9A8E6), 3);
        line(const Offset(169, 241), const Offset(199, 247),
            const Color(0xFFB9A8E6), 3);
        tile('ማ', 241, 159, FidelColors.gold, .12);
    }
    for (final p in [
      const Offset(45, 268),
      const Offset(323, 261),
      const Offset(392, 248)
    ]) {
      line(p, p + const Offset(-5, -12), const Color(0xFF239E7D), 2);
      line(p, p + const Offset(5, -16), const Color(0xFF239E7D), 2);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) => oldDelegate.world != world;
}
