import 'package:flutter/material.dart';

import '../../core/games/life_play.dart';

/// Original, offline ingredient illustrations; no emoji or remote fonts.
class LifeFoodArt extends StatelessWidget {
  const LifeFoodArt(this.item, {super.key, required this.size});
  final LifeItem item;
  final double size;

  static bool supports(LifeItem item) =>
      item.index <= LifeItem.vegetables.index;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _FoodPainter(item)),
      );
}

class _FoodPainter extends CustomPainter {
  const _FoodPainter(this.item);
  final LifeItem item;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    final paint = Paint()..isAntiAlias = true;
    void oval(double x, double y, double w, double h, Color color) {
      paint.color = color;
      canvas.drawOval(Rect.fromLTWH(x, y, w, h), paint);
    }

    void shape(Path path, Color color) {
      paint.color = color;
      canvas.drawPath(path, paint);
    }

    switch (item) {
      case LifeItem.banana:
        shape(
          Path()
            ..moveTo(10, 18)
            ..quadraticBezierTo(17, 44, 57, 18)
            ..quadraticBezierTo(59, 50, 29, 53)
            ..quadraticBezierTo(10, 50, 7, 25)
            ..close(),
          const Color(0xFFF7C844),
        );
        oval(6, 15, 8, 9, const Color(0xFF8A6238));
        oval(53, 15, 7, 9, const Color(0xFF8A6238));
      case LifeItem.carrot:
        for (var i = 0; i < 3; i++) {
          oval(27 + i * 7.0, 3 + i * 3.0, 12, 22, const Color(0xFF4E9C54));
        }
        shape(
          Path()
            ..moveTo(24, 19)
            ..quadraticBezierTo(38, 11, 48, 27)
            ..lineTo(10, 59)
            ..close(),
          const Color(0xFFF18D42),
        );
        oval(23, 30, 11, 4, const Color(0xFFBF692F));
        oval(15, 43, 8, 3, const Color(0xFFBF692F));
      case LifeItem.water:
        shape(
          Path()
            ..moveTo(32, 4)
            ..quadraticBezierTo(9, 31, 10, 42)
            ..cubicTo(10, 65, 54, 65, 54, 42)
            ..quadraticBezierTo(55, 31, 32, 4)
            ..close(),
          const Color(0xFF53ADE2),
        );
        oval(19, 36, 8, 15, const Color(0xFFC1F0FF));
      case LifeItem.injera:
        oval(4, 10, 56, 46, const Color(0xFFC38A53));
        oval(7, 9, 50, 42, const Color(0xFFE8BB79));
        for (var i = 0; i < 9; i++) {
          oval(14 + (i % 3) * 14.0, 15 + (i ~/ 3) * 12.0, 4, 3,
              const Color(0xFFB68752));
        }
      case LifeItem.vegetables:
        oval(23, 20, 18, 39, const Color(0xFF71AF59));
        oval(9, 6, 28, 32, const Color(0xFF348761));
        oval(30, 7, 26, 32, const Color(0xFF4EA85F));
        oval(20, 3, 25, 29, const Color(0xFF65B862));
      default:
        oval(8, 26, 48, 31, const Color(0xFF9CB8DA));
        oval(4, 15, 56, 30, const Color(0xFFE0EAF4));
        final color = switch (item) {
          LifeItem.oats => const Color(0xFFB98D5B),
          LifeItem.rice => const Color(0xFFFDF5DE),
          LifeItem.lentils => const Color(0xFFE89D56),
          _ => const Color(0xFF854A3C),
        };
        for (var i = 0; i < 12; i++) {
          final width = item == LifeItem.beans ? 10.0 : 6.0;
          final height = item == LifeItem.rice ? 9.0 : 5.0;
          oval(12 + (i % 4) * 10.0, 19 + (i ~/ 4) * 7.0, width, height,
              color);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FoodPainter oldDelegate) => oldDelegate.item != item;
}
