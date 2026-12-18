import 'dart:ui' show SemanticsFlag;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/design/fidel_choice_chip.dart';
import 'package:fidel_kids/core/design/fidel_status_panel.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';

void main() {
  testWidgets(
      'choice chip exposes checked state, keyboard activation and non-color feedback',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      var selected = false;
      var changes = 0;
      await tester.pumpWidget(MaterialApp(
          theme: fidelTheme(),
          home: Scaffold(
              body: StatefulBuilder(
                  builder: (context, setState) => FidelChoiceChip(
                      label: 'Two choices',
                      selected: selected,
                      onSelected: (value) => setState(() {
                            selected = value;
                            changes++;
                          }))))));
      var node = tester.getSemantics(find.byType(FidelChoiceChip));
      expect(node.hasFlag(SemanticsFlag.hasCheckedState), isTrue);
      expect(node.hasFlag(SemanticsFlag.isChecked), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(changes, 1);
      expect(selected, isTrue);
      node = tester.getSemantics(find.byType(FidelChoiceChip));
      expect(node.hasFlag(SemanticsFlag.isChecked), isTrue);
      expect(tester.widget<ChoiceChip>(find.byType(ChoiceChip)).showCheckmark,
          isTrue);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: FidelChoiceChip(
                  label: 'Disabled', selected: true, onSelected: null))));
      expect(
          tester
              .getSemantics(find.byType(FidelChoiceChip))
              .hasFlag(SemanticsFlag.isEnabled),
          isFalse);
    } finally {
      handle.dispose();
    }
  });
  for (final size in [const Size(320, 260), const Size(800, 320)]) {
    testWidgets('status actions remain reachable at $size and 200% text',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var retries = 0;
      await tester.pumpWidget(MaterialApp(
          theme: fidelTheme(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!),
          home: Scaffold(
              body: FidelStatusPanel(
                  message:
                      'Saved progress could not be opened. Your learning has not been reset.',
                  action: FilledButton(
                      onPressed: () => retries++,
                      child: const Text('Retry'))))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Retry'), 120);
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });
  }
  test(
      'core text pairs preserve at least 4.5 contrast without changing the palette',
      () {
    double contrast(Color a, Color b) {
      final values = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (values.last + .05) / (values.first + .05);
    }

    for (final surface in [
      FidelColors.paper,
      FidelColors.cream,
      FidelColors.sky,
      FidelColors.mint,
      FidelColors.peach,
      FidelColors.lavender,
      FidelColors.sunbeam
    ]) {
      expect(contrast(FidelColors.ink, surface), greaterThanOrEqualTo(4.5));
      expect(contrast(FidelColors.muted, surface), greaterThanOrEqualTo(4.5));
    }
    expect(
        contrast(FidelColors.primary, Colors.white), greaterThanOrEqualTo(4.5));
  });
}
