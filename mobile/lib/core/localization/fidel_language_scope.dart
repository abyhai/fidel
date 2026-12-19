import 'package:flutter/widgets.dart';

/// All Navigator routes share the saved UI language without recreating rounds.
/// Standalone hosts retain their explicit constructor-language fallback.
class FidelLanguageScope extends InheritedWidget {
  const FidelLanguageScope(
      {super.key, required this.amharic, required super.child});
  final bool amharic;
  static bool amharicOf(BuildContext context, {required bool fallback}) =>
      context
          .dependOnInheritedWidgetOfExactType<FidelLanguageScope>()
          ?.amharic ??
      fallback;
  @override
  bool updateShouldNotify(FidelLanguageScope oldWidget) =>
      amharic != oldWidget.amharic;
}
