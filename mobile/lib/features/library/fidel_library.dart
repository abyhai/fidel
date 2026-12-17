import 'package:flutter/material.dart';
import '../../core/audio/pronunciation_button.dart';
import '../../core/curriculum/fidel_catalog.dart';
import '../../core/localization/fidel_strings.dart';

const fidelOrderNames = ['ግዕዝ', 'ካዕብ', 'ሣልስ', 'ራብዕ', 'ኃምስ', 'ሳድስ', 'ሳብዕ'];
const fidelOrderSounds = ['ä', 'u', 'i', 'a', 'e', 'ə', 'o'];

class FidelLibrary extends StatefulWidget {
  const FidelLibrary({super.key, required this.strings});
  final FidelStrings strings;
  @override
  State<FidelLibrary> createState() => _FidelLibraryState();
}

class _FidelLibraryState extends State<FidelLibrary> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final am = widget.strings.amharic;
    final families = FidelCatalog.families.where((family) =>
      query.isEmpty || family.orders.any((glyph) => glyph.contains(query))).toList();
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: am ? 'ፊደል ፈልግ' : 'Search Fidel',
            hintText: 'ሀ, ሙ, ቤ',
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) => setState(() => query = value.trim()),
        )),
      Padding(padding: const EdgeInsets.all(8), child: Text(
        am ? '${families.length} የፊደል ቤተሰቦች' : '${families.length} Fidel families')),
      Expanded(child: families.isEmpty
        ? Center(child: Text(am ? 'ፊደል አልተገኘም' : 'No matching letters'))
        : GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 180, mainAxisExtent: 100,
            crossAxisSpacing: 12, mainAxisSpacing: 12),
          itemCount: families.length,
          itemBuilder: (context, index) {
            final family = families[index];
            final selected = family.orders.indexOf(query);
            return Card(clipBehavior: Clip.antiAlias, child: InkWell(
              onTap: () => showDialog<void>(context: context, builder: (_) =>
                _FamilyDialog(family: family, strings: widget.strings,
                  initialOrder: selected < 0 ? 0 : selected)),
              child: Center(child: Text(family.orders.first,
                style: const TextStyle(fontSize: 40))),
            ));
          },
        )),
    ]);
  }
}

class _FamilyDialog extends StatefulWidget {
  const _FamilyDialog({required this.family, required this.strings, required this.initialOrder});
  final FidelFamily family;
  final FidelStrings strings;
  final int initialOrder;
  @override
  State<_FamilyDialog> createState() => _FamilyDialogState();
}

class _FamilyDialogState extends State<_FamilyDialog> {
  late int selected = widget.initialOrder;
  @override
  Widget build(BuildContext context) {
    final am = widget.strings.amharic;
    return AlertDialog(
      title: Text(am ? 'የፊደል ቤተሰብ' : 'Fidel family'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(widget.family.orders[selected], style: const TextStyle(fontSize: 64),
          semanticsLabel: widget.family.orders[selected]),
        Text('${fidelOrderNames[selected]} · ${selected + 1}/7'),
        Text(am ? 'የድምፅ ምልክት: ${fidelOrderSounds[selected]}' :
          'Vowel guide: ${fidelOrderSounds[selected]}'),
        PronunciationButton(glyph: widget.family.orders[selected], amharic: am),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < 7; i++)
            ChoiceChip(label: Text(widget.family.orders[i], style: const TextStyle(fontSize: 24)),
              selected: selected == i, onSelected: (_) => setState(() => selected = i)),
        ]),
        const SizedBox(height: 12),
        Text(am ? 'የፊደሎቹን ቅርጽ አወዳድር።' : 'Compare the shapes of the seven letters.'),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.strings.close))],
    );
  }
}
