@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:fidel_kids/core/games/life_play.dart';
import 'package:fidel_kids/core/design/mascot.dart';
import 'package:fidel_kids/features/games/life_world_shortcuts.dart';
import 'package:fidel_kids/core/journey/journey_preferences.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets('capture Anbessa technology lab with real bundled fonts',
      (tester) async {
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
    final directory = Directory('build/technology-captures')
      ..createSync(recursive: true);
    for (final amharic in [false, true]) {
      await tester.binding.setSurfaceSize(
          amharic ? const Size(1024, 1000) : const Size(390, 920));
      final repository = SqliteProfileRepository(sqlite3.openInMemory());
      addTearDown(repository.close);
      final profile =
          ChildProfile(id: 'capture-gardener', ageBand: AgeBand.earlyReader);
      await repository.completeSetup(InitialJourneySetup(
          profile: profile,
          language: amharic ? AppLanguage.am : AppLanguage.en));
      final snapshot = await repository.loadLifePlayRewards(profile.id);
      for (final mission in [
        LifeMissionId.breakfast,
        LifeMissionId.yogurtbowl,
        LifeMissionId.avocadotoast,
        LifeMissionId.greetings,
        LifeMissionId.devices,
        LifeMissionId.feelings,
      ]) {
        await repository.completeLifePlayMission(snapshot.binding, mission);
      }
      final key = GlobalKey();
      await tester
          .pumpWidget(RepaintBoundary(key: key, child: journeyApp(repository)));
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
          await tester.scrollUntilVisible(finder, 180,
              scrollable: find.byType(Scrollable).last);
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final shortcuts = find.byType(LifeWorldShortcuts);
      final context = tester.element(shortcuts);
      await tester.runAsync(() async {
        final assets = [
          for (final mascot in FidelMascot.values)
            AssetImage('assets/mascots/${mascot.name}.webp'),
        ];
        final loads = assets.map((asset) => precacheImage(asset, context));
        await Future.wait(loads);
      });
      await tester.pumpAndSettle();
      final raw = find.byType(RawImage);
      final images = find.descendant(of: shortcuts, matching: raw);
      final shortcutImages = tester.widgetList<RawImage>(images);
      expect(shortcutImages, hasLength(LifeWorld.values.length));
      expect(shortcutImages.every((image) => image.image != null), isTrue);
      final suffix = amharic ? 'am-tablet' : 'en-phone';
      await save('life-home-$suffix');
      await tap('life-shortcut-technology');
      await save('technology-map-$suffix');
      await tap('life-mission-computerbuilder');
      await save('technology-builder-$suffix');
      await tap('life-choice-screen');
      await tap('life-next');
      await tap('life-choice-keyboard');
      await tap('life-next');
      await tap('life-choice-mouse');
      await tap('life-next');
      await tap('life-choice-speaker');
      await save('technology-built-$suffix');
      await tap('life-map');
      await tap('life-mission-robotroute');
      await save('technology-robot-$suffix');
      for (final command in ['up', 'up', 'right', 'right']) {
        await tap('life-command-$command');
      }
      await tap('life-program-run');
      await save('technology-complete-$suffix');
      expect((await repository.evidenceSummary(profile.id)).lifePlay.stars, 8);
      expect((await repository.evidenceSummary(profile.id)).lifePlay.completed,
          contains(LifeMissionId.robotroute));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
}
