import 'package:flutter/material.dart';
import '../../core/curriculum/fidel_catalog.dart';
import '../../core/localization/fidel_strings.dart';

class FidelLibrary extends StatelessWidget {
  const FidelLibrary({super.key, required this.strings});
  final FidelStrings strings;
  @override
  Widget build(BuildContext context) => GridView.builder(
    padding: const EdgeInsets.all(16),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 180, mainAxisExtent: 100,
      crossAxisSpacing: 12, mainAxisSpacing: 12),
    itemCount: FidelCatalog.families.length,
    itemBuilder: (context, index) {
      final family = FidelCatalog.families[index];
      return Card(clipBehavior: Clip.antiAlias, child: InkWell(
        onTap: () => showDialog<void>(context: context, builder: (context) =>
          AlertDialog(title: Text(family.orders.first),
            content: Wrap(spacing: 16, runSpacing: 16,
              children: [for (final glyph in family.orders)
                Text(glyph, style: const TextStyle(fontSize: 32))]),
            actions: [TextButton(onPressed: () => Navigator.pop(context),
              child: Text(strings.close))])),
        child: Center(child: Text(family.orders.first,
          style: const TextStyle(fontSize: 40))),
      ));
    },
  );
}
