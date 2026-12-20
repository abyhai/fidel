import 'package:fidel_kids/features/home/adventure_home.dart';
import 'package:fidel_kids/features/library/fidel_library.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/journey_app_fixture.dart';

void main() {
  testWidgets('short landscape changes navigation without resetting Learn',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpReadyJourney(tester);
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    final library = tester.state(find.byType(FidelLibrary));
    expect(find.byType(NavigationRail), findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(1000, 360));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.state(find.byType(FidelLibrary)), same(library));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.state(find.byType(FidelLibrary)), same(library));
    expect(tester.takeException(), isNull);
  });

  for (final amharic in [false, true]) {
    for (final size in [
      const Size(320, 640),
      const Size(1000, 360),
      const Size(1024, 768),
      const Size(1440, 1000),
    ]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Home $size, text $scale, Amharic $amharic',
            (tester) async {
          await tester.binding.setSurfaceSize(size);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(() {
            tester.binding.setSurfaceSize(null);
            tester.platformDispatcher.clearTextScaleFactorTestValue();
          });
          await pumpReadyJourney(tester, amharic: amharic);
          expect(tester.takeException(), isNull);
          final scrollable = find.descendant(
              of: find.byType(AdventureHome),
              matching: find.byType(Scrollable));
          for (final destination in ['letters', 'games', 'words', 'treasure']) {
            final card = find.byKey(ValueKey('home-world-$destination'));
            await tester.scrollUntilVisible(card, 200, scrollable: scrollable);
            final action =
                find.descendant(of: card, matching: find.byType(InkWell));
            await tester.ensureVisible(action);
            await tester.pumpAndSettle();
            expect(action.hitTestable(), findsOneWidget);
            expect(tester.getSize(card).width, greaterThanOrEqualTo(140));
            expect(tester.takeException(), isNull);
          }
          final practice = find.byKey(const ValueKey('daily-matching-card'));
          await tester.scrollUntilVisible(practice, 200,
              scrollable: scrollable);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('four learning choices make a balanced desktop row',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpReadyJourney(tester);
    final positions = [
      for (final name in ['letters', 'games', 'words', 'treasure'])
        tester.getTopLeft(find.byKey(ValueKey('home-world-$name'))),
    ];
    expect(positions.map((point) => point.dy).toSet(), hasLength(1));
    expect(positions.map((point) => point.dx).toSet(), hasLength(4));
    expect(
        positions.first.dy,
        lessThan(tester
            .getTopLeft(find.byKey(const ValueKey('daily-matching-card')))
            .dy));
  });
}
