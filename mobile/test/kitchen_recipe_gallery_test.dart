import 'dart:ui' show SemanticsFlag;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/features/games/kitchen_recipe_gallery.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pumpKitchen(WidgetTester tester,
    {required bool amharic,
    double scale = 1,
    int stars = 0,
    Set<LifeMissionId> completed = const {},
    ValueChanged<LifeMission>? onOpen}) async {
  await tester.pumpWidget(MaterialApp(
      theme: fidelTheme(),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: Scaffold(
          body: ListView(padding: const EdgeInsets.all(16), children: [
        KitchenWelcome(amharic: amharic, completed: completed),
        KitchenRecipeGallery(
            amharic: amharic,
            completed: completed,
            isUnlocked: (mission) => stars >= mission.requiredStars,
            onOpen: onOpen),
      ]))));
  await tester.pumpAndSettle();
}

Finder card(LifeMissionId id) =>
    find.byKey(ValueKey('kitchen-card-${id.name}'));
Finder art(LifeMissionId id) =>
    find.descendant(of: card(id), matching: find.byType(KitchenDishArt));

Future<void> reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 180);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final amharic in [false, true]) {
    for (final size in [
      const Size(320, 640),
      const Size(768, 1024),
      const Size(1024, 768)
    ]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('recipe pictures reachable $size, $scale, Amharic $amharic',
            (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final opened = <LifeMissionId>[];
          await pumpKitchen(tester,
              amharic: amharic,
              scale: scale,
              onOpen: (mission) => opened.add(mission.id));
          for (final mission
              in lifeMissions.where((mission) => mission.meal != null)) {
            await reveal(tester, art(mission.id));
            expect(tester.getSize(art(mission.id)).height,
                greaterThanOrEqualTo(100));
            expect(find.text(FidelStrings(amharic).message(mission.titleKey)),
                findsOneWidget);
            await tester.tapAt(tester.getCenter(art(mission.id)));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
          expect(opened, [
            LifeMissionId.breakfast,
            LifeMissionId.yogurtbowl,
            LifeMissionId.avocadotoast
          ]);
        });
      }
    }
  }

  testWidgets(
      'locked dishes have readable labels and disabled button semantics',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await pumpKitchen(tester, amharic: false, onOpen: (_) {});
      await reveal(tester, card(LifeMissionId.lunch));
      final node = tester.getSemantics(card(LifeMissionId.lunch));
      expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
      expect(node.hasFlag(SemanticsFlag.hasEnabledState), isTrue);
      expect(node.hasFlag(SemanticsFlag.isEnabled), isFalse);
      expect(node.label, contains('Injera with lentils and carrots'));
      expect(node.label, contains('Opens at 3 stars'));
      final title =
          tester.widget<Text>(find.text('Injera with lentils and carrots'));
      expect(title.style!.color, FidelColors.ink);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'saved recipe flags fill only their own stickers and retain replay',
      (tester) async {
    final opened = <LifeMissionId>[];
    await pumpKitchen(tester,
        amharic: false,
        stars: 3,
        completed: {LifeMissionId.yogurtbowl},
        onOpen: (mission) => opened.add(mission.id));
    expect(find.text('Recipes completed: 1 of 9'), findsOneWidget);
    for (final id in [LifeMissionId.breakfast, LifeMissionId.yogurtbowl]) {
      final sticker = find.byKey(ValueKey('kitchen-sticker-${id.name}'));
      final icon = tester.widget<Icon>(
          find.descendant(of: sticker, matching: find.byType(Icon)));
      expect(
          icon.icon,
          id == LifeMissionId.yogurtbowl
              ? Icons.star_rounded
              : Icons.restaurant_rounded);
    }
    for (final id in [
      LifeMissionId.yogurtbowl,
      LifeMissionId.lunch,
      LifeMissionId.dinner
    ]) {
      await reveal(tester, art(id));
      await tester.tapAt(tester.getCenter(art(id)));
      await tester.pumpAndSettle();
    }
    expect(opened, [LifeMissionId.yogurtbowl, LifeMissionId.lunch]);
  });

  testWidgets('available recipe supports keyboard activation through its card',
      (tester) async {
    LifeMissionId? opened;
    await pumpKitchen(tester,
        amharic: false, onOpen: (mission) => opened = mission.id);
    await reveal(tester, art(LifeMissionId.breakfast));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(opened, LifeMissionId.breakfast);
  });
}
