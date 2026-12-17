import 'package:flutter/material.dart';

enum FidelIconType {
  home,
  learn,
  play,
  read,
  spark,
  arrow,
  leaf,
  mountain,
  sun,
  train,
  search,
  heart,
  check,
  lock,
  people,
  sound,
  close,
  delete,
}

/// Original rounded monoline icons drawn on a consistent 24px grid.
class FidelIcon extends StatelessWidget {
  const FidelIcon(this.type, {super.key, this.size = 24, this.color});
  final FidelIconType type;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
          child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
            painter: _IconPainter(
                type,
                color ??
                    IconTheme.of(context).color ??
                    const Color(0xFF5B45C8))),
      ));
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.type, this.color);
  final FidelIconType type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void path(List<Offset> points, {bool close = false}) {
      final p = Path()..moveTo(points.first.dx, points.first.dy);
      for (final pt in points.skip(1)) {
        p.lineTo(pt.dx, pt.dy);
      }
      if (close) p.close();
      canvas.drawPath(p, pen);
    }

    void line(double x, double y, double x2, double y2) =>
        canvas.drawLine(Offset(x, y), Offset(x2, y2), pen);
    void circle(double x, double y, double r) =>
        canvas.drawCircle(Offset(x, y), r, pen);
    void box(
            double x, double y, double w, double h, double r) =>
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
            pen);
    switch (type) {
      case FidelIconType.home:
        path([const Offset(3, 10), const Offset(12, 3), const Offset(21, 10)]);
        path([
          const Offset(5, 9),
          const Offset(5, 21),
          const Offset(19, 21),
          const Offset(19, 9)
        ]);
        path([
          const Offset(10, 21),
          const Offset(10, 15),
          const Offset(14, 15),
          const Offset(14, 21)
        ]);
      case FidelIconType.learn:
        box(4, 3, 16, 18, 4);
        line(8, 8, 16, 8);
        line(8, 12, 14, 12);
        line(8, 16, 11, 16);
      case FidelIconType.play:
        canvas.drawPath(
            Path()
              ..moveTo(7, 6)
              ..cubicTo(2, 5, 0, 19, 5, 20)
              ..cubicTo(8, 21, 8, 17, 11, 17)
              ..lineTo(13, 17)
              ..cubicTo(16, 17, 16, 21, 19, 20)
              ..cubicTo(24, 19, 22, 5, 17, 6)
              ..close(),
            pen);
        line(5, 11, 10, 11);
        line(7.5, 8.5, 7.5, 13.5);
        circle(16, 10, 0.65);
        circle(18, 13, 0.65);
      case FidelIconType.read:
        canvas.drawPath(
            Path()
              ..moveTo(12, 6)
              ..quadraticBezierTo(6, 2, 2, 5)
              ..lineTo(2, 20)
              ..quadraticBezierTo(6, 17, 12, 21)
              ..quadraticBezierTo(18, 17, 22, 20)
              ..lineTo(22, 5)
              ..quadraticBezierTo(18, 2, 12, 6)
              ..lineTo(12, 21),
            pen);
        line(6, 9, 9, 10);
        line(15, 10, 18, 9);
      case FidelIconType.spark:
        path([
          const Offset(12, 2),
          const Offset(14.5, 9.5),
          const Offset(22, 12),
          const Offset(14.5, 14.5),
          const Offset(12, 22),
          const Offset(9.5, 14.5),
          const Offset(2, 12),
          const Offset(9.5, 9.5)
        ], close: true);
      case FidelIconType.arrow:
        line(4, 12, 20, 12);
        path([const Offset(14, 6), const Offset(20, 12), const Offset(14, 18)]);
      case FidelIconType.leaf:
        canvas.drawPath(
            Path()
              ..moveTo(5, 19)
              ..cubicTo(-1, 7, 10, 2, 21, 3)
              ..cubicTo(22, 14, 16, 24, 5, 19)
              ..lineTo(16, 8),
            pen);
        line(11, 13, 10, 8);
        line(11, 13, 16, 14);
      case FidelIconType.mountain:
        path([
          const Offset(2, 21),
          const Offset(9, 5),
          const Offset(14, 15),
          const Offset(17, 10),
          const Offset(23, 21)
        ], close: true);
        path([const Offset(7, 10), const Offset(9, 12), const Offset(11, 10)]);
        circle(18, 4, 2);
      case FidelIconType.sun:
        circle(12, 12, 4);
        for (final p in [
          [12.0, 2.0, 12.0, 4.0],
          [12.0, 20.0, 12.0, 22.0],
          [2.0, 12.0, 4.0, 12.0],
          [20.0, 12.0, 22.0, 12.0],
          [5.0, 5.0, 6.5, 6.5],
          [17.5, 17.5, 19.0, 19.0],
          [5.0, 19.0, 6.5, 17.5],
          [17.5, 6.5, 19.0, 5.0]
        ]) {
          line(p[0], p[1], p[2], p[3]);
        }
      case FidelIconType.train:
        box(5, 2, 14, 17, 4);
        box(8, 6, 8, 5, 1);
        circle(8.5, 15, 0.7);
        circle(15.5, 15, .7);
        line(7, 19, 4, 23);
        line(17, 19, 20, 23);
        line(6, 22, 18, 22);
      case FidelIconType.search:
        circle(10, 10, 6.5);
        line(15, 15, 21, 21);
      case FidelIconType.heart:
        canvas.drawPath(
            Path()
              ..moveTo(12, 21)
              ..cubicTo(9, 18, 2, 13, 2, 7)
              ..cubicTo(2, 1, 10, 1, 12, 6)
              ..cubicTo(14, 1, 22, 1, 22, 7)
              ..cubicTo(22, 13, 15, 18, 12, 21),
            pen);
      case FidelIconType.check:
        path([const Offset(5, 12), const Offset(10, 17), const Offset(20, 6)]);
      case FidelIconType.lock:
        box(4, 10, 16, 12, 3);
        canvas.drawPath(
            Path()
              ..moveTo(8, 10)
              ..lineTo(8, 6)
              ..cubicTo(8, 0, 16, 0, 16, 6)
              ..lineTo(16, 10),
            pen);
        circle(12, 15, 1);
        line(12, 16, 12, 18);
      case FidelIconType.people:
        circle(9, 7, 3.5);
        circle(18, 9, 2.5);
        canvas.drawArc(
            const Rect.fromLTWH(2, 13, 14, 14), 3.14, 3.14, false, pen);
        canvas.drawArc(const Rect.fromLTWH(15, 14, 8, 8), 3.5, 2.7, false, pen);
      case FidelIconType.sound:
        path([
          const Offset(3, 9),
          const Offset(7, 9),
          const Offset(12, 5),
          const Offset(12, 19),
          const Offset(7, 15),
          const Offset(3, 15)
        ], close: true);
        canvas.drawArc(
            const Rect.fromLTWH(10, 6, 10, 12), -1.1, 2.2, false, pen);
        canvas.drawArc(const Rect.fromLTWH(10, 2, 18, 20), -1, 2, false, pen);
      case FidelIconType.close:
        line(6, 6, 18, 18);
        line(18, 6, 6, 18);
      case FidelIconType.delete:
        path([
          const Offset(5, 7),
          const Offset(6, 21),
          const Offset(18, 21),
          const Offset(19, 7)
        ]);
        line(3, 6, 21, 6);
        path([
          const Offset(9, 6),
          const Offset(9, 3),
          const Offset(15, 3),
          const Offset(15, 6)
        ]);
        line(10, 10, 10, 17);
        line(14, 10, 14, 17);
    }
  }

  @override
  bool shouldRepaint(_IconPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}
