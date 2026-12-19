import 'package:flutter/material.dart';
import 'fidel_theme.dart';

/// Explicit checked state survives the pinned HTML renderer's selected-chip
/// ARIA gap. Physical keyboard/pointer behavior remains Material's ChoiceChip.
class FidelChoiceChip extends StatelessWidget {
  const FidelChoiceChip(
      {super.key,
      required this.label,
      required this.selected,
      required this.onSelected});
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        checked: selected,
        inMutuallyExclusiveGroup: true,
        enabled: onSelected != null,
        onTap: onSelected == null ? null : () => onSelected!(!selected),
        child: ExcludeSemantics(
            child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: onSelected,
          showCheckmark: true,
          checkmarkColor: FidelColors.primary,
          selectedColor: FidelColors.lavender,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          side: BorderSide(
              color: selected ? FidelColors.primary : FidelColors.border),
        )),
      );
}
