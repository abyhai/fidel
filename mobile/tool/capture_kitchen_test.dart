@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/features/games/life_play_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets('capture Buna kitchen with real bundled fonts', (tester) async {
    for (final family in {
      'Nunito': [
        'Nunito.ttf',
        'Nunito-600.ttf',
        'Nunito-700.ttf',
        'Nunito-800.ttf',
        'Nunito-900.ttf'
      ],
      'NotoSansEthiopic': ['NotoSansEthiopic.ttf', 'NotoSansEthiopic-700.ttf'],
      'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
    }.entries) {
      final loader = FontLoader(family.key);
      for (final asset in family.value) {
        loader.addFont(rootBundle.load(
            family.key == 'MaterialIcons' ? asset : 'assets/fonts/$asset'));
      }
      await loader.load();
    }
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final directory = Directory('build/kitchen-captures')
      ..createSync(recursive: true);
    for (final amharic in [false, true]) {
      await tester.binding.setSurfaceSize(
          amharic ? const Size(1024, 1000) : const Size(390, 920));
      final repository = SqliteProfileRepository(sqlite3.openInMemory());
      addTearDown(repository.close);
      final profile =
          ChildProfile(id: 'capture-chef', ageBand: AgeBand.earlyReader);
      await repository.completeSetup(InitialJourneySetup(
          profile: profile,
          language: amharic ? AppLanguage.am : AppLanguage.en));
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: journeyApp(repository,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: fidelTheme(),
                  builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(disableAnimations: true),
                      child: child!),
                  home: LifePlayScreen(profile: profile, amharic: amharic)))));
      await tester.pumpAndSettle();
      Future<void> save(String name) async {
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final snapshot =
            (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
        final bytes = await tester.runAsync(
            () => snapshot.toByteData(format: ui.ImageByteFormat.png));
        await tester.runAsync(() => File('${directory.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List()));
        snapshot.dispose();
      }

      Future<void> tap(String value) async {
        final finder = find.byKey(ValueKey(value));
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(finder, 180);
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final suffix = amharic ? 'am-tablet' : 'en-phone';
      await save('kitchen-map-$suffix');
      await tap('life-mission-yogurtbowl');
      for (final item in [
        LifeItem.washhands,
        LifeItem.yogurt,
        LifeItem.banana,
        LifeItem.strawberry,
      ]) {
        await tap('life-choice-${item.name}');
        await tap('life-next');
      }
      await save('kitchen-count-$suffix');
      await tap('life-choice-number2');
      await tap('life-next');
      await tap('life-choice-serve');
      await save('kitchen-complete-$suffix');
      expect((await repository.evidenceSummary(profile.id)).lifePlay.completed,
          {LifeMissionId.yogurtbowl});
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
