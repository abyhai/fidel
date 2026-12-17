import 'support/journey_app_fixture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tabs retain library search and an unfinished reading activity',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpReadyJourney(tester);
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ሙ');
    await tester.pumpAndSettle();
    expect(find.text('1 Fidel families'), findsOneWidget);

    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Build this word'), 150);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build this word'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'ማ'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'ማ'));
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsOneWidget);

    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    expect(find.text('1 Fidel families'), findsOneWidget);
    expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'ሙ');
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsOneWidget);
    expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ማ'))
            .onPressed,
        isNull);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Well done!'), findsOneWidget);
    expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ማ'))
            .onPressed,
        isNull);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsOneWidget);
  });

  for (final amharic in [false, true]) {
    testWidgets('shell and home support large text in locale $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpReadyJourney(tester,
          wrapper: (app) => MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: app));
      if (amharic) {
        await tester.tap(find.text('አማርኛ'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      final guide = find.text(amharic ? 'ቴራ' : 'Tera');
      await tester.scrollUntilVisible(guide, 200);
      await tester.ensureVisible(guide);
      await tester.pumpAndSettle();
      await tester.tap(guide);
      await tester.pumpAndSettle();
      expect(
          find.textContaining(amharic ? 'ቴራ፦' : 'Tera says:'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
