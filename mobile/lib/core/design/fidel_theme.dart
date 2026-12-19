import 'package:flutter/material.dart';
import 'fidel_icon.dart';

abstract final class FidelColors {
  // Playful surfaces stay light; the violet action color and navy text stay
  // deep enough to read comfortably against them.
  static const primary = Color(0xFF5B45C8);
  static const forest = Color(0xFF256C56);
  static const cream = Color(0xFFF6FBFF);
  static const paper = Color(0xFFFFFFFF);
  static const ink = Color(0xFF29344F);
  static const muted = Color(0xFF52627B);
  static const border = Color(0xFFDCE6F5);
  static const mint = Color(0xFFD6F5E7);
  static const gold = Color(0xFFFFD65A);
  static const coral = Color(0xFFF58B77);
  static const purple = Color(0xFF7958D8);
  static const sunshine = gold;
  static const sky = Color(0xFFD8EFFF);
  static const green = Color(0xFF75D9A5);
  static const pink = Color(0xFFFFE0ED);
  static const peach = Color(0xFFFFE3C7);
  static const lavender = Color(0xFFE9DFFF);
  static const sunbeam = Color(0xFFFFF1B4);
}

ThemeData fidelTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    fontFamilyFallback: const ['NotoSansEthiopic'],
    scaffoldBackgroundColor: FidelColors.cream,
    colorScheme: const ColorScheme.light(
      primary: FidelColors.primary,
      onPrimary: Colors.white,
      secondary: FidelColors.coral,
      surface: FidelColors.paper,
      onSurface: FidelColors.ink,
      outline: FidelColors.border,
      error: Color(0xFFAD483B),
    ),
  );
  return base.copyWith(
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const RotatedBox(
          quarterTurns: 2,
          child: FidelIcon(FidelIconType.arrow, color: FidelColors.primary)),
      closeButtonIconBuilder: (_) =>
          const FidelIcon(FidelIconType.close, color: FidelColors.primary),
    ),
    textTheme: base.textTheme
        .copyWith(
          displaySmall: const TextStyle(
              fontSize: 40,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.4),
          headlineLarge: const TextStyle(
              fontSize: 34,
              height: 1.18,
              fontWeight: FontWeight.w800,
              letterSpacing: -1),
          headlineMedium: const TextStyle(
              fontSize: 28,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7),
          titleLarge: const TextStyle(
              fontSize: 21,
              height: 1.3,
              fontWeight: FontWeight.w800,
              letterSpacing: -.4),
          titleMedium:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          bodyLarge: const TextStyle(fontSize: 16, height: 1.55),
          bodyMedium: const TextStyle(fontSize: 14, height: 1.5),
          labelLarge:
              const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        )
        .apply(
            fontFamily: 'Nunito',
            fontFamilyFallback: const ['NotoSansEthiopic'],
            bodyColor: FidelColors.ink,
            displayColor: FidelColors.ink),
    appBarTheme: const AppBarTheme(
        backgroundColor: FidelColors.cream,
        surfaceTintColor: Colors.transparent,
        foregroundColor: FidelColors.ink,
        elevation: 0,
        centerTitle: false),
    cardTheme: CardTheme(
      color: FidelColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: FidelColors.border)),
    ),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
      backgroundColor: FidelColors.primary,
      foregroundColor: Colors.white,
      minimumSize: const Size(48, 54),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    )),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
      foregroundColor: FidelColors.primary,
      minimumSize: const Size(48, 52),
      side: const BorderSide(color: FidelColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    )),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            textStyle: const TextStyle(
                fontFamily: 'Nunito',
                fontFamilyFallback: ['NotoSansEthiopic'],
                fontWeight: FontWeight.w800))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: FidelColors.paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: FidelColors.border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: FidelColors.border)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: FidelColors.primary, width: 2)),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: FidelColors.paper,
      selectedColor: FidelColors.lavender,
      side: const BorderSide(color: FidelColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.all(8),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: FidelColors.paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: FidelColors.lavender,
      height: 78,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontFamily: 'Nunito',
            fontFamilyFallback: const ['NotoSansEthiopic'],
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? FidelColors.primary
                : FidelColors.muted,
          )),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: FidelColors.lavender,
      selectedLabelTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontFamilyFallback: ['NotoSansEthiopic'],
          fontWeight: FontWeight.w800,
          color: FidelColors.primary),
      unselectedLabelTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontFamilyFallback: ['NotoSansEthiopic'],
          fontWeight: FontWeight.w700,
          color: FidelColors.muted),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: FidelColors.primary,
        linearTrackColor: FidelColors.lavender,
        linearMinHeight: 8),
    dividerTheme:
        const DividerThemeData(color: FidelColors.border, thickness: 1),
    tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
            color: FidelColors.primary,
            borderRadius: BorderRadius.circular(10))),
  );
}
