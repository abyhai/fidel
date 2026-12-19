import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/journey/journey_preferences.dart';

FidelMascot mascotFor(JourneyCompanion companion) =>
    FidelMascot.values.byName(companion.name);

String companionName(JourneyCompanion companion, bool amharic) =>
    switch (companion) {
      JourneyCompanion.buna => FidelStrings(amharic).message('s_ce08e5b34c2b'),
      JourneyCompanion.tera => FidelStrings(amharic).message('s_b6f0443f1d91'),
      JourneyCompanion.anbessa =>
        FidelStrings(amharic).message('s_7659962eadeb'),
    };

class CompanionPicker extends StatelessWidget {
  const CompanionPicker(
      {super.key,
      required this.selected,
      required this.onSelected,
      this.amharic = false,
      this.enabled = true});
  final JourneyCompanion? selected;
  final ValueChanged<JourneyCompanion> onSelected;
  final bool amharic, enabled;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - 20) / 3;
        return Wrap(spacing: 10, runSpacing: 12, children: [
          for (final friend in JourneyCompanion.values)
            SizedBox(
                width: width,
                child: Semantics(
                    button: true,
                    selected: selected == friend,
                    label: companionName(friend, amharic),
                    child: Material(
                        color: selected == friend
                            ? FidelColors.lavender
                            : FidelColors.paper,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                            side: BorderSide(
                                color: selected == friend
                                    ? FidelColors.primary
                                    : FidelColors.border,
                                width: selected == friend ? 2 : 1)),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                            onTap: enabled ? () => onSelected(friend) : null,
                            child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(6, 14, 6, 12),
                                child: Column(children: [
                                  ExcludeSemantics(
                                      child: ClipOval(
                                          child: MascotImage(
                                              mascot: mascotFor(friend),
                                              size: width
                                                  .clamp(40, 118)
                                                  .toDouble(),
                                              fit: BoxFit.cover,
                                              alignment: Alignment.topCenter))),
                                  const SizedBox(height: 10),
                                  Text(companionName(friend, amharic),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 8),
                                  FidelIcon(
                                      selected == friend
                                          ? FidelIconType.check
                                          : FidelIconType.heart,
                                      size: 20,
                                      color: FidelColors.primary),
                                ])))))),
        ]);
      });
}
