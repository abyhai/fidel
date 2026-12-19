import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import '../../core/reading/reading_catalog.dart';

String readingCategoryLabel(ReadingCategory? category, bool amharic) =>
    switch (category) {
      null => FidelStrings(amharic).message('s_99f7e8d4f5db'),
      ReadingCategory.food => FidelStrings(amharic).message('s_63a7bbc0abb5'),
      ReadingCategory.home => FidelStrings(amharic).message('s_47e17697b31c'),
      ReadingCategory.nature => FidelStrings(amharic).message('s_ab27475f42de'),
      ReadingCategory.family => FidelStrings(amharic).message('s_1ae082c4b356'),
      ReadingCategory.objects =>
        FidelStrings(amharic).message('s_f1cce2af3e21'),
    };

class ReadingDisplayControl extends StatelessWidget {
  const ReadingDisplayControl(
      {super.key,
      required this.large,
      required this.amharic,
      required this.onChanged});
  final bool large, amharic;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(FidelStrings(amharic).message('s_659171fbbe49')),
            for (final value in [false, true])
              ChoiceChip(
                label: Text(value
                    ? (FidelStrings(amharic).message('s_212da6ce1c16'))
                    : (FidelStrings(amharic).message('s_a7c92101d3a7'))),
                selected: large == value,
                onSelected: onChanged == null ? null : (_) => onChanged!(value),
                materialTapTargetSize: MaterialTapTargetSize.padded,
              ),
          ]);
}
