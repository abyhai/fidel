import 'support/journey_app_fixture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/features/home/adventure_home.dart';
import 'package:fidel_kids/features/library/fidel_library.dart';

void main() {
  testWidgets('inactive retained tabs cannot receive keyboard focus',
      (tester) async {
    await pumpReadyJourney(tester);
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    final home =
        tester.element(find.byType(AdventureHome, skipOffstage: false));
    final library = tester.element(find.byType(FidelLibrary));
    expect(Focus.of(home).descendants.every((node) => !node.canRequestFocus),
        isTrue);
    expect(Focus.of(library).descendants.any((node) => node.canRequestFocus),
        isTrue);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(
        Focus.of(home).descendants.any((node) => node.canRequestFocus), isTrue);
  });
  testWidgets('phone navigation and language toggle', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpReadyJourney(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Explore Fidel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore Fidel'));
    await tester.pumpAndSettle();
    expect(find.text('ሀ'), findsOneWidget);
    await tester.tap(find.text('አማርኛ'));
    await tester.pumpAndSettle();
    expect(find.text('English'), findsOneWidget);
  });
  testWidgets('narrow phone home has no layout overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpReadyJourney(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Explore Fidel'), findsOneWidget);
  });
  testWidgets('tablet uses navigation rail', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpReadyJourney(tester);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
