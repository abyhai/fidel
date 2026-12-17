import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'fidel_theme.dart';

/// A short, decorative celebration. Content and controls remain available
/// throughout; reduced motion shows the same stars without movement.
class CelebrationFrame extends StatefulWidget {
  const CelebrationFrame(
      {super.key, required this.child, this.celebrate = true});
  final Widget child;
  final bool celebrate;

  @override
  State<CelebrationFrame> createState() => _CelebrationFrameState();
}

class _CelebrationFrameState extends State<CelebrationFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  bool started = false;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 850));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.celebrate) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.value = 1;
      started = true;
    } else if (!started) {
      started = true;
      controller.forward();
    }
  }

  @override
  void didUpdateWidget(CelebrationFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.celebrate && !oldWidget.celebrate) {
      started = true;
      if (MediaQuery.disableAnimationsOf(context)) {
        controller.value = 1;
      } else {
        controller.forward(from: 0);
      }
    } else if (!widget.celebrate) {
      started = false;
      controller.reset();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (widget.celebrate)
            Positioned.fill(
                child: IgnorePointer(
                    child: ExcludeSemantics(
              child: AnimatedBuilder(
                  animation: controller,
                  builder: (_, __) => CustomPaint(
                        painter: _CelebrationPainter(controller.value),
                      )),
            ))),
        ],
      );
}

class _CelebrationPainter extends CustomPainter {
  const _CelebrationPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final ease = Curves.easeOutCubic.transform(progress);
    const colors = [
      FidelColors.gold,
      FidelColors.coral,
      FidelColors.purple,
      FidelColors.green
    ];
    final paint = Paint();
    for (var i = 0; i < 12; i++) {
      final left = i.isEven;
      final x = left ? 10.0 + (i % 3) * 8 : size.width - 10 - (i % 3) * 8;
      final y =
          16.0 + (i ~/ 2) * math.min(size.height / 7, 38) - (1 - ease) * 18;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate((1 - ease) * (left ? -1 : 1));
      paint.color = colors[i % colors.length].withValues(alpha: .9);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, 3 + ease, paint);
      } else {
        final radius = 4.0 + ease * 2;
        final star = Path()
          ..moveTo(0, -radius)
          ..quadraticBezierTo(1, -1, radius, 0)
          ..quadraticBezierTo(1, 1, 0, radius)
          ..quadraticBezierTo(-1, 1, -radius, 0)
          ..quadraticBezierTo(-1, -1, 0, -radius)
          ..close();
        canvas.drawPath(star, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CelebrationPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
