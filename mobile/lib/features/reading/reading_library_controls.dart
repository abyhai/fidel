import 'package:flutter/material.dart';
import '../../core/reading/reading_catalog.dart';

String readingCategoryLabel(ReadingCategory? category, bool amharic) =>
    switch (category) {
      null => amharic ? 'ሁሉም' : 'All words',
      ReadingCategory.food => amharic ? 'ምግብ' : 'Food',
      ReadingCategory.home => amharic ? 'ቤት' : 'Home',
      ReadingCategory.nature => amharic ? 'ተፈጥሮ' : 'Nature',
      ReadingCategory.family => amharic ? 'ቤተሰብ' : 'Family',
      ReadingCategory.objects => amharic ? 'ዕቃዎች' : 'Objects',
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
            Text(amharic ? 'የፊደል መጠን' : 'Text size'),
            for (final value in [false, true])
              ChoiceChip(
                label: Text(value
                    ? (amharic ? 'ትልቅ' : 'Large')
                    : (amharic ? 'መደበኛ' : 'Standard')),
                selected: large == value,
                onSelected: onChanged == null ? null : (_) => onChanged!(value),
                materialTapTargetSize: MaterialTapTargetSize.padded,
              ),
          ]);
}
