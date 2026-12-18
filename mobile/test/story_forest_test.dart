import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/reading/reading_catalog.dart';
import 'package:fidel_kids/features/reading/story_forest_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'reading_catalog_test.dart' show readingFixture;

void main() {
  Future<void> showReader(WidgetTester tester, ReadingCatalog catalog,
          {bool amharic = false}) =>
      tester.pumpWidget(MaterialApp(
          theme: fidelTheme(),
          home: StoryReaderScreen(
              amharic: amharic,
              catalog: catalog,
              passageId: 'reading.story.fixture')));

  Future<void> tap(WidgetTester tester, String text) async {
    final finder = find.text(text);
    await tester.scrollUntilVisible(finder, 150);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    expect(finder.hitTestable(), findsOneWidget);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('bundled Story Forest truthfully has no reviewed stories',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: fidelTheme(), home: const StoryForestScreen(amharic: false)));
    await tester.pumpAndSettle();
    expect(find.text('Stories are growing'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('draft story cannot be opened by direct ID', (tester) async {
    await showReader(tester, readingFixture(approved: false));
    await tester.pumpAndSettle();
    expect(find.text('This story is not available.'), findsOneWidget);
    expect(find.text('Synthetic first page.'), findsNothing);
  });

  testWidgets(
      'reviewed fixture pages independently, rereads and fences stale actions',
      (tester) async {
    await showReader(tester, readingFixture());
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 2'), findsOneWidget);
    final previous = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Previous page'));
    expect(previous.onPressed, isNull);
    final staleNext = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next page'))
        .onPressed!;
    await tap(tester, 'Next page');
    staleNext();
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 2'), findsOneWidget);
    expect(find.text('Synthetic last page.'), findsOneWidget);
    await tap(tester, 'Previous page');
    expect(find.text('Page 1 of 2'), findsOneWidget);
    await tap(tester, 'Next page');
    await tap(tester, 'Read again');
    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'replacing content resets page and rejects old navigation callbacks',
      (tester) async {
    await showReader(tester, readingFixture());
    await tester.pumpAndSettle();
    final staleNext = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Next page'))
        .onPressed!;
    await tap(tester, 'Next page');
    await showReader(
        tester,
        readingFixture(pages: const [
          ReadingPage(
              text: 'Replacement page.', illustrationId: 'reading.art.house')
        ]));
    await tester.pumpAndSettle();
    staleNext();
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final amharic in [false, true]) {
    testWidgets('reader fits 320px at 200% and large display, Amharic $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
          theme: fidelTheme(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(2), disableAnimations: true),
              child: child!),
          home: StoryReaderScreen(
              amharic: amharic,
              catalog: readingFixture(),
              passageId: 'reading.story.fixture')));
      await tester.pumpAndSettle();
      await tap(tester, amharic ? 'ትልቅ' : 'Large');
      await tap(tester, amharic ? 'ቀጣዩ ገጽ' : 'Next page');
      await tap(tester, amharic ? 'እንደገና አንብብ' : 'Read again');
      expect(find.text(amharic ? 'ገጽ 1 / 2' : 'Page 1 of 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
