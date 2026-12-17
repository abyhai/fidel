import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/features/library/fidel_library.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('search by non-root glyph and explore orders', (tester) async {
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
            home: Scaffold(body: FidelLibrary(strings: FidelStrings(false))))));
    expect(find.text('33 Fidel families'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ሙ');
    await tester.pumpAndSettle();
    expect(find.text('1 Fidel families'), findsOneWidget);
    await tester.tap(find.text('መ'));
    await tester.pumpAndSettle();
    expect(find.text('ካዕብ · 2/7'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'ሚ'));
    await tester.pumpAndSettle();
    expect(find.text('ሣልስ · 3/7'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('No matching letters'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('33 Fidel families'), findsOneWidget);
  });
}
