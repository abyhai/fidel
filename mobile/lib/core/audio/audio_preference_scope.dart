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
