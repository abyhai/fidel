@TestOn('vm')
library;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/design/celebration_frame.dart';
import 'package:fidel_kids/core/design/mascot.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import 'package:fidel_kids/features/library/fidel_library.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/journey_app_fixture.dart';

void main() {
  Future<void> tapVisible(WidgetTester tester, Finder finder,
      {double scroll = 180}) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, scroll,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('word building retries without consuming a tile and completes',
      (tester) async {
    final repository = await readyJourneyRepository();
    await tester.pumpWidget(journeyApp(repository,
        child: MaterialApp(
            theme: fidelTheme(),
            home: const Scaffold(body: ReadingScreen(amharic: false)))));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Build this word'));
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ር'));
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byType(CelebrationFrame), findsNothing);
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ማ'));
    expect(find.text('Well done!'), findsOneWidget);
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ር'));
    expect(find.text('Word complete!'), findsOneWidget);
    expect(find.byType(CelebrationFrame), findsOneWidget);
    expect(tester.widget<MascotImage>(find.byType(MascotImage)).mascot,
        FidelMascot.buna);
    expect(
        find.widgetWithText(OutlinedButton, 'ር').evaluate().single.widget,
        isA<OutlinedButton>()
            .having((button) => button.onPressed, 'onPressed', isNull));
    await tester.scrollUntilVisible(find.text('Next word'), 150);
    await tapVisible(tester, find.text('Next word'));
    expect(find.text('House'), findsOneWidget);
    expect(find.text('Build this word'), findsOneWidget);
    expect(find.text('Word complete!'), findsNothing);
  });

  testWidgets('word collection supports direct navigation and restarting',
      (tester) async {
    final repository = await readyJourneyRepository();
    await tester.pumpWidget(journeyApp(repository,
        child: MaterialApp(
            theme: fidelTheme(),
            home: const Scaffold(body: ReadingScreen(amharic: false)))));
    await tester.pumpAndSettle();
    final next = find.widgetWithText(TextButton, 'Next word');
    await tester.scrollUntilVisible(next, 180,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final staleNext = tester.widget<TextButton>(next).onPressed!;
    await tapVisible(tester, find.text('8'), scroll: -180);
    expect(find.text('Book'), findsOneWidget);
    await tapVisible(tester, find.text('Build this word'));
    final used = find.widgetWithText(OutlinedButton, 'መ');
    await tapVisible(tester, used);
    staleNext();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Book'), -180,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Book'), findsOneWidget);
    await tester.scrollUntilVisible(used, 180,
        scrollable: find.byType(Scrollable).first);
    expect(tester.widget<OutlinedButton>(used).onPressed, isNull);
    await tapVisible(tester, find.text('1'), scroll: -180);
    expect(find.text('Honey'), findsOneWidget);
    expect(find.text('Build this word'), findsOneWidget);
  });

  testWidgets('completed word can restart with reduced motion', (tester) async {
    final repository = await readyJourneyRepository();
    await tester.pumpWidget(journeyApp(repository,
        child: MaterialApp(
          theme: fidelTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const Scaffold(body: ReadingScreen(amharic: false)),
        )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore words'));
    await tester.pump();
    expect(
        find.widgetWithText(ChoiceChip, 'Food').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Explore words'));
    await tester.pump();
    expect(find.widgetWithText(ChoiceChip, 'Food').hitTestable(), findsNothing);
    await tapVisible(tester, find.text('Build this word'));
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ማ'));
    await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ር'));
    expect(find.text('Word complete!'), findsOneWidget);
    expect(find.byType(CelebrationFrame), findsOneWidget);
    await tapVisible(tester, find.text('Build it again'));
    expect(find.text('Word complete!'), findsNothing);
    expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'ማ'))
            .onPressed,
        isNotNull);
    expect(tester.takeException(), isNull);
  });

  for (final amharic in [false, true]) {
    testWidgets(
        'learning screens fit narrow phones with large text, Amharic: $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final screen in [
        FidelLibrary(strings: FidelStrings(amharic)),
        ReadingScreen(amharic: amharic),
      ]) {
        final repository = await readyJourneyRepository(amharic: amharic);
        await tester.pumpWidget(KeyedSubtree(
            key: ValueKey(screen.runtimeType),
            child: journeyApp(repository,
                child: MaterialApp(
                    theme: fidelTheme(),
                    builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(context)
                            .copyWith(textScaler: TextScaler.linear(2)),
                        child: child!),
                    home: Scaffold(body: screen)))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (screen is ReadingScreen) {
          await tapVisible(
              tester, find.text(amharic ? 'ቃሉን ሥራ' : 'Build this word'));
          await tapVisible(tester, find.widgetWithText(OutlinedButton, 'ማ'));
          expect(find.text(amharic ? 'በጣም ጥሩ!' : 'Well done!'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
}
