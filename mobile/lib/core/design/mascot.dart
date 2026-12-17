import 'package:flutter/material.dart';

enum FidelMascot { buna, tera, anbessa }

class MascotImage extends StatelessWidget {
  const MascotImage({super.key, required this.mascot, this.size = 96});
  final FidelMascot mascot;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/mascots/${mascot.name}.webp',
    width: size, height: size, fit: BoxFit.contain,
    semanticLabel: switch (mascot) {
      FidelMascot.buna => 'Buna the gelada',
      FidelMascot.tera => 'Tera the mountain nyala',
      FidelMascot.anbessa => 'Anbessa the lion',
    },
  );
}
