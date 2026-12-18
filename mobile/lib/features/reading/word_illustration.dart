import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/design/fidel_theme.dart';

class WordIllustration extends CustomPainter {
  const WordIllustration(this.wordIndex);
  final int wordIndex;
  static const ink = FidelColors.ink;
  static const ochre = FidelColors.gold;
  static const terracotta = FidelColors.coral;
  static const light = Color(0xFFFFF7D9);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 176, size.height / 148);
    final fill = Paint()
      ..color = const [
        FidelColors.peach,
        FidelColors.sky,
        FidelColors.sky,
        FidelColors.lavender,
        FidelColors.mint,
        FidelColors.pink,
        FidelColors.peach,
        FidelColors.lavender,
      ][wordIndex];
    canvas.drawOval(const Rect.fromLTWH(10, 4, 156, 136), fill);
    fill.color = ink.withValues(alpha: 0.08);
    canvas.drawOval(const Rect.fromLTWH(34, 124, 108, 11), fill);
    switch (wordIndex) {
      case 0:
        _honey(canvas);
      case 1:
        _house(canvas);
      case 2:
        _water(canvas);
      case 3:
        _sun(canvas);
      case 4:
        _milk(canvas);
      case 5:
        _portrait(canvas, mother: true);
      case 6:
        _portrait(canvas, mother: false);
      default:
        _book(canvas);
    }
    canvas.restore();
  }

  Paint get stroke => Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void shape(Canvas c, Path path, Color color, {bool outlined = true}) {
    c.drawPath(path, Paint()..color = color);
    if (outlined) c.drawPath(path, stroke);
  }

  void rounded(Canvas c, Rect rect, double radius, Color color,
      {bool outlined = true}) {
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    c.drawRRect(rrect, Paint()..color = color);
    if (outlined) c.drawRRect(rrect, stroke);
  }

  void _honey(Canvas c) {
    rounded(c, const Rect.fromLTWH(48, 47, 80, 78), 19, ochre);
    rounded(c, const Rect.fromLTWH(46, 35, 84, 18), 7, terracotta);
    shape(
        c,
        Path()
          ..moveTo(50, 54)
          ..lineTo(127, 54)
          ..lineTo(127, 67)
          ..quadraticBezierTo(119, 75, 115, 65)
          ..lineTo(115, 79)
          ..quadraticBezierTo(109, 91, 102, 79)
          ..lineTo(102, 62)
          ..quadraticBezierTo(88, 73, 74, 62)
          ..quadraticBezierTo(58, 73, 50, 62)
          ..close(),
        light,
        outlined: false);
    rounded(c, const Rect.fromLTWH(67, 82, 42, 27), 8, light, outlined: false);
    final heart = Path()
      ..moveTo(88, 101)
      ..cubicTo(68, 88, 87, 85, 88, 92)
      ..cubicTo(90, 85, 108, 88, 88, 101)
      ..close();
    shape(c, heart, terracotta, outlined: false);
    final wing = Paint()..color = FidelColors.sky;
    c.drawOval(const Rect.fromLTWH(127, 15, 17, 21), wing);
    c.drawOval(const Rect.fromLTWH(139, 17, 14, 20), wing);
    c.drawOval(const Rect.fromLTWH(126, 30, 27, 17), Paint()..color = ochre);
    c.drawLine(const Offset(137, 32), const Offset(137, 44), stroke);
    c.drawCircle(const Offset(148, 36), 2, Paint()..color = ink);
  }

  void _house(Canvas c) {
    rounded(c, const Rect.fromLTWH(43, 66, 91, 58), 5, light);
    shape(
        c,
        Path()
          ..moveTo(33, 68)
          ..lineTo(86, 25)
          ..quadraticBezierTo(89, 22, 92, 25)
          ..lineTo(144, 68)
          ..close(),
        terracotta);
    rounded(c, const Rect.fromLTWH(78, 88, 23, 36), 5, ink);
    rounded(c, const Rect.fromLTWH(53, 80, 15, 17), 3, FidelColors.sky);
    rounded(c, const Rect.fromLTWH(110, 80, 15, 17), 3, FidelColors.sky);
    c.drawCircle(const Offset(95, 106), 1.5, Paint()..color = light);
    c.drawCircle(const Offset(31, 113), 14, Paint()..color = FidelColors.green);
    c.drawCircle(
        const Offset(143, 117), 11, Paint()..color = FidelColors.green);
    c.drawLine(const Offset(31, 116), const Offset(31, 130), stroke);
  }

  void _water(Canvas c) {
    shape(
        c,
        Path()
          ..moveTo(59, 49)
          ..lineTo(118, 49)
          ..lineTo(111, 122)
          ..quadraticBezierTo(88, 132, 66, 122)
          ..close(),
        FidelColors.sky);
    shape(
        c,
        Path()
          ..moveTo(62, 73)
          ..quadraticBezierTo(77, 66, 90, 73)
          ..quadraticBezierTo(103, 79, 115, 73)
          ..lineTo(111, 121)
          ..quadraticBezierTo(88, 130, 66, 121)
          ..close(),
        const Color(0xFF49BBE8),
        outlined: false);
    c.drawLine(
        const Offset(74, 89),
        const Offset(77, 114),
        Paint()
          ..color = light
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round);
    shape(
        c,
        Path()
          ..moveTo(134, 31)
          ..cubicTo(132, 41, 120, 47, 126, 56)
          ..cubicTo(133, 65, 147, 58, 142, 49)
          ..close(),
        const Color(0xFF49BBE8),
        outlined: false);
    shape(
        c,
        Path()
          ..moveTo(44, 21)
          ..cubicTo(42, 30, 33, 35, 37, 42)
          ..cubicTo(42, 48, 52, 43, 49, 35)
          ..close(),
        const Color(0xFF49BBE8),
        outlined: false);
  }

  void _sun(Canvas c) {
    for (var i = 0; i < 12; i++) {
      final angle = i * pi / 6;
      c.drawLine(
          Offset(88 + cos(angle) * 44, 72 + sin(angle) * 44),
          Offset(88 + cos(angle) * 55, 72 + sin(angle) * 55),
          Paint()
            ..color = ochre
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round);
    }
    c.drawCircle(const Offset(88, 72), 33, Paint()..color = ochre);
    c.drawCircle(const Offset(78, 70), 2.5, Paint()..color = ink);
    c.drawCircle(const Offset(98, 70), 2.5, Paint()..color = ink);
    c.drawArc(
        const Rect.fromLTWH(79, 72, 18, 14), 0.15, pi - 0.3, false, stroke);
    c.drawCircle(const Offset(69, 80), 4,
        Paint()..color = terracotta.withValues(alpha: 0.35));
    c.drawCircle(const Offset(107, 80), 4,
        Paint()..color = terracotta.withValues(alpha: 0.35));
  }

  void _milk(Canvas c) {
    shape(
        c,
        Path()
          ..moveTo(69, 38)
          ..lineTo(107, 38)
          ..lineTo(107, 53)
          ..quadraticBezierTo(123, 62, 123, 77)
          ..lineTo(123, 119)
          ..quadraticBezierTo(123, 127, 115, 127)
          ..lineTo(61, 127)
          ..quadraticBezierTo(53, 127, 53, 119)
          ..lineTo(53, 77)
          ..quadraticBezierTo(53, 62, 69, 53)
          ..close(),
        FidelColors.paper);
    rounded(c, const Rect.fromLTWH(66, 25, 44, 18), 5, const Color(0xFF49BBE8));
    rounded(c, const Rect.fromLTWH(53, 80, 70, 30), 2, FidelColors.sky,
        outlined: false);
    c.drawOval(const Rect.fromLTWH(78, 84, 20, 21), Paint()..color = light);
    c.drawLine(
        const Offset(67, 66),
        const Offset(64, 73),
        Paint()
          ..color = light
          ..strokeWidth = 4);
  }

  void _portrait(Canvas c, {required bool mother}) {
    shape(
        c,
        Path()
          ..moveTo(42, 126)
          ..quadraticBezierTo(44, 89, 88, 89)
          ..quadraticBezierTo(132, 89, 134, 126)
          ..close(),
        mother ? terracotta : FidelColors.purple);
    rounded(c, const Rect.fromLTWH(78, 79, 20, 24), 7, const Color(0xFFB87951),
        outlined: false);
    c.drawOval(const Rect.fromLTWH(58, 27, 60, 62),
        Paint()..color = const Color(0xFF3E3A30));
    if (mother) {
      c.drawCircle(
          const Offset(104, 25), 15, Paint()..color = const Color(0xFF3E3A30));
    }
    rounded(c, const Rect.fromLTWH(65, 42, 46, 49), 21, const Color(0xFFC68D64),
        outlined: false);
    shape(
        c,
        Path()
          ..moveTo(61, 49)
          ..lineTo(64, 31)
          ..quadraticBezierTo(88, 16, 113, 36)
          ..lineTo(113, 51)
          ..quadraticBezierTo(96, 47, 88, 38)
          ..quadraticBezierTo(79, 49, 61, 49)
          ..close(),
        const Color(0xFF3E3A30),
        outlined: false);
    c.drawCircle(const Offset(78, 62), 2, Paint()..color = ink);
    c.drawCircle(const Offset(98, 62), 2, Paint()..color = ink);
    c.drawArc(const Rect.fromLTWH(81, 69, 14, 9), 0.1, pi - 0.2, false,
        stroke..strokeWidth = 2);
    if (mother) {
      shape(
          c,
          Path()
            ..moveTo(63, 94)
            ..quadraticBezierTo(88, 116, 113, 94)
            ..lineTo(117, 102)
            ..quadraticBezierTo(88, 126, 59, 102)
            ..close(),
          light,
          outlined: false);
    } else {
      c.drawLine(const Offset(88, 105), const Offset(88, 125),
          stroke..strokeWidth = 2);
      c.drawCircle(const Offset(94, 112), 1.5, Paint()..color = light);
      c.drawCircle(const Offset(94, 120), 1.5, Paint()..color = light);
    }
  }

  void _book(Canvas c) {
    shape(
        c,
        Path()
          ..moveTo(30, 35)
          ..quadraticBezierTo(61, 29, 88, 43)
          ..quadraticBezierTo(114, 29, 146, 35)
          ..lineTo(146, 118)
          ..quadraticBezierTo(112, 112, 88, 126)
          ..quadraticBezierTo(60, 112, 30, 118)
          ..close(),
        FidelColors.purple);
    shape(
        c,
        Path()
          ..moveTo(36, 28)
          ..quadraticBezierTo(65, 26, 88, 40)
          ..quadraticBezierTo(114, 26, 140, 28)
          ..lineTo(140, 110)
          ..quadraticBezierTo(114, 106, 88, 119)
          ..quadraticBezierTo(64, 106, 36, 110)
          ..close(),
        light);
    c.drawLine(
        const Offset(88, 42), const Offset(88, 117), stroke..strokeWidth = 2);
    for (var i = 0; i < 3; i++) {
      c.drawLine(
          Offset(101, 61 + i * 12.0),
          Offset(126, 57 + i * 12.0),
          Paint()
            ..color = terracotta.withValues(alpha: 0.55)
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round);
    }
    c.drawLine(
        const Offset(62, 86), const Offset(62, 58), stroke..strokeWidth = 2);
    shape(
        c,
        Path()
          ..moveTo(61, 71)
          ..quadraticBezierTo(42, 72, 48, 54)
          ..quadraticBezierTo(63, 53, 61, 71)
          ..close(),
        FidelColors.green,
        outlined: false);
    shape(
        c,
        Path()
          ..moveTo(63, 65)
          ..quadraticBezierTo(63, 45, 77, 47)
          ..quadraticBezierTo(79, 62, 63, 65)
          ..close(),
        FidelColors.green,
        outlined: false);
  }

  @override
  bool shouldRepaint(WordIllustration oldDelegate) =>
      wordIndex != oldDelegate.wordIndex;
}
