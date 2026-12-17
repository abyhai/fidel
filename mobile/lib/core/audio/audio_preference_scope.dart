import 'package:flutter/widgets.dart';

class AudioPreferenceScope extends InheritedWidget {
  const AudioPreferenceScope(
      {super.key, required this.soundEnabled, required super.child});
  final bool soundEnabled;
  static bool soundEnabledOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AudioPreferenceScope>()
          ?.soundEnabled ??
      true;
  @override
  bool updateShouldNotify(AudioPreferenceScope oldWidget) =>
      soundEnabled != oldWidget.soundEnabled;
}

/// IndexedStack retains widgets; audibility follows the selected tab explicitly.
class AudioVisibilityScope extends InheritedWidget {
  const AudioVisibilityScope(
      {super.key, required this.visible, required super.child});
  final bool visible;
  static bool visibleOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AudioVisibilityScope>()
          ?.visible ??
      true;
  @override
  bool updateShouldNotify(AudioVisibilityScope oldWidget) =>
      visible != oldWidget.visible;
}
