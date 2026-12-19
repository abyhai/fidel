import 'package:flutter/material.dart';

import '../../core/games/life_play.dart';

/// Original, offline ingredient illustrations; no emoji or remote fonts.
class LifeFoodArt extends StatelessWidget {
  const LifeFoodArt(this.item, {super.key, required this.size});
  final LifeItem item;
  final double size;

  static bool supports(LifeItem item) =>
      item.index <= LifeItem.vegetables.index ||
      const {
        LifeItem.yogurt,
        LifeItem.strawberry,
        LifeItem.bread,
        LifeItem.avocado,
        LifeItem.tomato,
        LifeItem.pasta,
        LifeItem.peas,
        LifeItem.chickpeas,
        LifeItem.potato,
      }.contains(item);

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
      case LifeItem.yogurt:
        shape(
          Path()
            ..moveTo(10, 18)
            ..lineTo(54, 18)
            ..lineTo(48, 55)
            ..lineTo(16, 55)
            ..close(),
          const Color(0xFF91BCE7),
        );
        oval(8, 9, 48, 19, const Color(0xFFCDE6F7));
        oval(13, 12, 38, 13, const Color(0xFFFFFCED));
        oval(24, 29, 16, 16, const Color(0xFFFFFCED));
      case LifeItem.strawberry:
        shape(
          Path()
            ..moveTo(8, 26)
            ..quadraticBezierTo(6, 9, 32, 12)
            ..quadraticBezierTo(59, 8, 56, 28)
            ..quadraticBezierTo(52, 44, 32, 59)
            ..quadraticBezierTo(12, 45, 8, 26)
            ..close(),
          const Color(0xFFE95469),
        );
        for (var i = 0; i < 8; i++) {
          oval(17 + (i % 3) * 11.0, 23 + (i ~/ 3) * 10.0, 3, 5,
              const Color(0xFFFFD582));
        }
        for (var i = 0; i < 3; i++) {
          oval(16 + i * 10.0, 6 + (i % 2) * 3.0, 22, 12,
              const Color(0xFF458A53));
        }
      case LifeItem.bread:
        shape(
          Path()
            ..moveTo(11, 54)
            ..lineTo(11, 28)
            ..cubicTo(-2, 4, 65, 4, 53, 28)
            ..lineTo(53, 54)
            ..close(),
          const Color(0xFFB57842),
        );
        shape(
          Path()
            ..moveTo(16, 49)
            ..lineTo(16, 26)
            ..cubicTo(7, 12, 57, 12, 48, 26)
            ..lineTo(48, 49)
            ..close(),
          const Color(0xFFF4CC8C),
        );
        oval(23, 24, 7, 5, const Color(0xFFD7A769));
        oval(35, 36, 5, 6, const Color(0xFFD7A769));
      case LifeItem.avocado:
        shape(
          Path()
            ..moveTo(32, 5)
            ..cubicTo(15, 8, 2, 35, 10, 48)
            ..cubicTo(20, 65, 48, 65, 55, 44)
            ..cubicTo(61, 30, 44, 7, 32, 5)
            ..close(),
          const Color(0xFF3F8154),
        );
        oval(13, 17, 38, 40, const Color(0xFFB9D568));
        oval(21, 29, 22, 24, const Color(0xFF986234));
      case LifeItem.tomato:
        oval(5, 16, 54, 42, const Color(0xFFE75643));
        oval(12, 21, 13, 16, const Color(0xFFF68C70));
        shape(
          Path()
            ..moveTo(32, 20)
            ..lineTo(17, 12)
            ..lineTo(29, 13)
            ..lineTo(33, 3)
            ..lineTo(37, 13)
            ..lineTo(49, 12)
            ..close(),
          const Color(0xFF498D59),
        );
      case LifeItem.pasta:
        oval(4, 11, 56, 46, const Color(0xFFE1EAF5));
        paint
          ..color = const Color(0xFFDDAF53)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 5; i++) {
          final y = 18 + i * 6.0;
          canvas.drawPath(
              Path()
                ..moveTo(14, y)
                ..cubicTo(29, y - 10, 36, y + 10, 50, y),
              paint);
        }
        paint.style = PaintingStyle.fill;
      case LifeItem.peas:
        for (var i = 0; i < 5; i++) {
          oval(9 + (i % 3) * 16.0, 14 + (i ~/ 3) * 20.0, 19, 19,
              const Color(0xFF6CAB52));
          oval(12 + (i % 3) * 16.0, 17 + (i ~/ 3) * 20.0, 6, 6,
              const Color(0xFFB7D87C));
        }
      case LifeItem.potato:
        oval(9, 10, 47, 46, const Color(0xFFC99A64));
        oval(15, 15, 33, 35, const Color(0xFFE2B97C));
        for (var i = 0; i < 4; i++) {
          oval(18 + (i % 2) * 17.0, 21 + (i ~/ 2) * 15.0, 4, 4,
              const Color(0xFFA87948));
        }
      default:
        oval(8, 26, 48, 31, const Color(0xFF9CB8DA));
        oval(4, 15, 56, 30, const Color(0xFFE0EAF4));
        final color = switch (item) {
          LifeItem.oats => const Color(0xFFB98D5B),
          LifeItem.rice => const Color(0xFFFDF5DE),
          LifeItem.lentils => const Color(0xFFE89D56),
          LifeItem.chickpeas => const Color(0xFFDDB776),
          _ => const Color(0xFF854A3C),
        };
        for (var i = 0; i < 12; i++) {
          final width =
              item == LifeItem.beans || item == LifeItem.chickpeas ? 10.0 : 6.0;
          final height = item == LifeItem.rice ? 9.0 : 5.0;
          oval(12 + (i % 4) * 10.0, 19 + (i ~/ 4) * 7.0, width, height, color);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FoodPainter oldDelegate) => oldDelegate.item != item;
}

/// A growing plate composed of original, bundled ingredient illustrations.
/// The accompanying text in the game supplies the accessible description.
class LifeKitchenPlate extends StatelessWidget {
  const LifeKitchenPlate(this.ingredients, {super.key});
  final List<LifeItem> ingredients;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: 220,
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FCFF),
            borderRadius: BorderRadius.circular(80),
            border: Border.all(color: const Color(0xFFB7D4E5), width: 5),
          ),
          child: Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final ingredient in ingredients)
                  LifeFoodArt(ingredient, size: 52),
                if (ingredients.isEmpty)
                  const Icon(Icons.restaurant,
                      size: 44, color: Color(0xFF7895B1)),
              ],
            ),
          ),
        ),
      );
}
