import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Solve the rendered challenge; never depend on a fixed production answer.
Future<void> unlockGrownUp(WidgetTester tester, {bool correct = true}) async {
  final prompt = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .map((s) => RegExp(r'(\d+) \+ (\d+)').firstMatch(s))
      .whereType<RegExpMatch>()
      .single;
  final solution = int.parse(prompt[1]!) + int.parse(prompt[2]!);
  final target = correct
      ? find.text('$solution')
      : find
          .byWidgetPredicate((w) =>
              w is Text &&
              int.tryParse(w.data ?? '') != null &&
              w.data != '$solution' &&
              find
                  .ancestor(
                      of: find.byWidget(w),
                      matching: find.byType(OutlinedButton))
                  .evaluate()
                  .isNotEmpty)
          .first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}
