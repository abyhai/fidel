import 'package:flutter/material.dart';

abstract final class FidelColors {
  static const purple = Color(0xFF7954C9);
  static const sunshine = Color(0xFFFFD447);
  static const sky = Color(0xFF49C6F2);
  static const green = Color(0xFF50D890);
  static const pink = Color(0xFFFF80B5);
  static const peach = Color(0xFFFFAD78);
  static const cream = Color(0xFFFFF9EE);
  static const ink = Color(0xFF24334B);
  static const lavender = Color(0xFFE7DFFF);
}

ThemeData fidelTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: FidelColors.purple),
  scaffoldBackgroundColor: FidelColors.cream,
  textTheme: const TextTheme(
    headlineMedium: TextStyle(fontWeight: FontWeight.w800, color: FidelColors.ink),
    titleLarge: TextStyle(fontWeight: FontWeight.w700, color: FidelColors.ink),
  ),
  filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
    minimumSize: const Size(48, 56),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  )),
);
