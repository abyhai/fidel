import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/audio/pronunciation_button.dart';
import '../../core/curriculum/fidel_catalog.dart';
import '../../core/design/fidel_icon.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/localization/fidel_strings.dart';

const fidelOrderNames = ['ግዕዝ', 'ካዕብ', 'ሣልስ', 'ራብዕ', 'ኃምስ', 'ሳድስ', 'ሳብዕ'];
const fidelOrderSounds = ['ä', 'u', 'i', 'a', 'e', 'ə', 'o'];
const _letterColors = [
  FidelColors.sky,
  FidelColors.sunbeam,
  FidelColors.lavender,
  FidelColors.mint,
  FidelColors.peach,
  FidelColors.pink,
];

class FidelLibrary extends StatefulWidget {
  const FidelLibrary({super.key, required this.strings});
  final FidelStrings strings;

  @override
  State<FidelLibrary> createState() => _FidelLibraryState();
}

class _FidelLibraryState extends State<FidelLibrary> {
  final searchController = TextEditingController();
  String query = '';

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final am = widget.strings.amharic;
    final families = FidelCatalog.families
        .where((family) =>
            query.isEmpty ||
            family.orders.any((glyph) => glyph.contains(query)))
        .toList();
    final textScale =
        math.max(1.0, MediaQuery.textScalerOf(context).scale(14) / 14);
    return Center(
        child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1120),
      child: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
          sliver: SliverToBoxAdapter(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LibraryWelcome(amharic: am),
              const SizedBox(height: 20),
              TextField(
                controller: searchController,
                decoration: InputDecoration(
                  prefixIcon: const Padding(
                      padding: EdgeInsets.all(14),
                      child: FidelIcon(FidelIconType.search, size: 22)),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: FidelStrings(am).message('s_32e9f09f0141'),
                          icon: const FidelIcon(FidelIconType.close, size: 18),
                          onPressed: () => setState(() {
                                searchController.clear();
                                query = '';
                              })),
                  labelText: FidelStrings(am).message('s_2a00babd1935'),
                  hintText: 'ሀ, ሙ, ቤ',
                  filled: true,
                  fillColor: FidelColors.paper,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: FidelColors.border)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: FidelColors.border)),
                ),
                onChanged: (value) => setState(() => query = value.trim()),
              ),
              const SizedBox(height: 24),
              Text(FidelStrings(am).familyCount(families.length),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: FidelColors.primary)),
              const SizedBox(height: 14),
              Text(widget.strings.message('library.reference_note'),
                  style:
                      const TextStyle(color: FidelColors.muted, height: 1.6)),
              const SizedBox(height: 14),
            ],
          )),
        ),
        if (families.isEmpty)
          SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const FidelIcon(FidelIconType.search,
                          size: 48, color: FidelColors.muted),
                      const SizedBox(height: 16),
                      Text(FidelStrings(am).message('s_f7344787169f'),
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(FidelStrings(am).message('s_7449f65fd536'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: FidelColors.muted)),
                    ]),
              ))
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 208,
                  mainAxisExtent: 190 * textScale,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16),
              itemCount: families.length,
              itemBuilder: (context, index) {
                final family = families[index];
                final selected = family.orders.indexOf(query);
                final familyIndex = FidelCatalog.families.indexOf(family);
                return _FamilyTile(
                  family: family,
                  number: familyIndex + 1,
                  amharic: am,
                  color: _letterColors[familyIndex % _letterColors.length],
                  onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => _FamilyDialog(
                          family: family,
                          strings: widget.strings,
                          initialOrder: selected < 0 ? 0 : selected)),
                );
              },
            ),
          ),
      ]),
    ));
  }
}

class _LibraryWelcome extends StatelessWidget {
  const _LibraryWelcome({required this.amharic});
  final bool amharic;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
        decoration: BoxDecoration(
            color: FidelColors.lavender,
            borderRadius: BorderRadius.circular(28)),
        child: LayoutBuilder(builder: (context, constraints) {
          final words =
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(FidelStrings(amharic).message('s_9e78a6ae0b84'),
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(FidelStrings(amharic).message('s_26439441e7b1'),
                style: const TextStyle(
                    color: FidelColors.primary,
                    fontWeight: FontWeight.w700,
                    height: 1.45)),
          ]);
          final portrait = ExcludeSemantics(
              child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
                color: FidelColors.peach,
                shape: BoxShape.circle,
                border: Border.all(color: FidelColors.paper, width: 4)),
            child: ClipOval(
                child: const MascotImage(
                    mascot: FidelMascot.tera,
                    size: 96,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter)),
          ));
          if (constraints.maxWidth < 360 &&
              MediaQuery.textScalerOf(context).scale(14) > 21) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [portrait, const SizedBox(height: 12), words]);
          }
          return Row(children: [
            Expanded(child: words),
            const SizedBox(width: 12),
            portrait,
          ]);
        }),
      );
}

class _FamilyTile extends StatefulWidget {
  const _FamilyTile(
      {required this.family,
      required this.number,
      required this.color,
      required this.amharic,
      required this.onTap});
  final FidelFamily family;
  final int number;
  final Color color;
  final bool amharic;
  final VoidCallback onTap;

  @override
  State<_FamilyTile> createState() => _FamilyTileState();
}

class _FamilyTileState extends State<_FamilyTile> {
  bool pressed = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: FidelStrings(widget.amharic)
            .message('s_e243ec9f9d70', [widget.family.orders.first]),
        child: DecoratedBox(
          decoration: BoxDecoration(
              color: Color.lerp(widget.color, FidelColors.primary, .15),
              borderRadius: BorderRadius.circular(28)),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 110),
            transform: Matrix4.translationValues(0, pressed ? 4 : 0, 0),
            padding: const EdgeInsets.only(bottom: 5),
            child: Material(
              color: widget.color,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                  side: BorderSide(
                      color: FidelColors.paper.withValues(alpha: .9),
                      width: 2)),
              child: InkWell(
                  onTap: widget.onTap,
                  onHighlightChanged: (value) =>
                      setState(() => pressed = value),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      Row(children: [
                        Text(widget.number.toString().padLeft(2, '0'),
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: FidelColors.muted)),
                        const Spacer(),
                        Transform.rotate(
                            angle: widget.number.isEven ? .15 : -.15,
                            child: Container(
                                width: 24,
                                height: 24,
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                    color: FidelColors.paper,
                                    borderRadius: BorderRadius.circular(8)),
                                child: const FidelIcon(FidelIconType.spark,
                                    size: 14, color: FidelColors.primary))),
                      ]),
                      Expanded(
                          child: Center(
                              child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                            color: FidelColors.paper.withValues(alpha: .78),
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                  color: FidelColors.primary
                                      .withValues(alpha: .07),
                                  offset: const Offset(0, 3)),
                            ]),
                        alignment: Alignment.center,
                        child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(widget.family.orders.first,
                                    style: const TextStyle(
                                        fontSize: 48,
                                        color: FidelColors.primary)))),
                      ))),
                      Text(
                          FidelStrings(widget.amharic)
                              .message('s_4979bc6b1dec'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: FidelColors.muted)),
                    ]),
                  )),
            ),
          ),
        ),
      );
}

class _FamilyDialog extends StatefulWidget {
  const _FamilyDialog(
      {required this.family,
      required this.strings,
      required this.initialOrder});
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
      backgroundColor: FidelColors.paper,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text(FidelStrings(am).message('s_28910844f33d')),
      content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22),
                decoration: BoxDecoration(
                    color: _letterColors[selected % _letterColors.length],
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: FidelColors.paper, width: 3),
                    boxShadow: [
                      BoxShadow(
                          color: FidelColors.primary.withValues(alpha: .10),
                          offset: const Offset(0, 5))
                    ]),
                child: Column(children: [
                  AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      child: Text(widget.family.orders[selected],
                          key: ValueKey(selected),
                          style: const TextStyle(
                              fontSize: 80, color: FidelColors.primary),
                          semanticsLabel: widget.family.orders[selected])),
                  const SizedBox(height: 6),
                  Text('${fidelOrderNames[selected]} · ${selected + 1}/7',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: FidelColors.primary)),
                  const SizedBox(height: 6),
                  Text(
                      FidelStrings(am).message(
                          's_14e49a38f4d0', [fidelOrderSounds[selected]]),
                      style: const TextStyle(color: FidelColors.muted)),
                ]),
              ),
              const SizedBox(height: 16),
              PronunciationButton(
                  glyph: widget.family.orders[selected], amharic: am),
              const SizedBox(height: 20),
              Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < 7; i++)
                      ChoiceChip(
                          label: Text(widget.family.orders[i],
                              style: const TextStyle(fontSize: 24)),
                          selected: selected == i,
                          showCheckmark: false,
                          selectedColor: FidelColors.primary,
                          backgroundColor:
                              _letterColors[i % _letterColors.length],
                          labelStyle: TextStyle(
                              color: selected == i
                                  ? FidelColors.paper
                                  : FidelColors.primary),
                          side: BorderSide(
                              color: selected == i
                                  ? FidelColors.primary
                                  : FidelColors.border),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 8),
                          onSelected: (_) => setState(() => selected = i)),
                  ]),
              const SizedBox(height: 20),
              Text(FidelStrings(am).message('s_1cc918a0cf46'),
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: FidelColors.muted, height: 1.5)),
            ]),
          )),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(widget.strings.close))
      ],
    );
  }
}
