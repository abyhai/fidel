import 'package:fidel_kids/core/design/mascot.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/features/home/adventure_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a high-five gets a friendly response without leaving home',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    int? destination;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: AdventureHome(
      strings: const FidelStrings(false),
      onSelect: (value) => destination = value,
    ))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('High-five Buna'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('High-five Buna'));
    await tester.pumpAndSettle();
    expect(find.text('High-five! Let’s learn together!'), findsOneWidget);
    expect(destination, isNull);
    await tester.tap(find.byTooltip('High-five Buna'));
    await tester.pumpAndSettle();
    expect(find.text('High-five! Let’s learn together!'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 640), const Size(1024, 768)]) {
    testWidgets('adventure dashboard at ${size.width}', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      int? destination;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: AdventureHome(
        strings: const FidelStrings(false),
        onSelect: (value) => destination = value,
      ))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(MascotImage), findsWidgets);
      await tester.ensureVisible(find.text('Explore Fidel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore Fidel'));
      expect(destination, 1);
      final market = find.text('Magic Market');
      await tester.scrollUntilVisible(market, 120,
          scrollable: find.byType(Scrollable));
      await Scrollable.ensureVisible(tester.element(market), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(market.hitTestable(), findsOneWidget);
      await tester.tap(market.hitTestable());
      expect(destination, 2);
      final forest = find.text('Story Forest');
      await tester.scrollUntilVisible(forest, 120,
          scrollable: find.byType(Scrollable));
      await Scrollable.ensureVisible(tester.element(forest), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(forest.hitTestable(), findsOneWidget);
      await tester.tap(forest.hitTestable());
      expect(destination, 3);
      expect(tester.takeException(), isNull);
    });
  }
}
