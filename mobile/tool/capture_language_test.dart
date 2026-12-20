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
  testWidgets('capture Buna word safari with real bundled fonts',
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
    final directory = Directory('build/language-captures')
      ..createSync(recursive: true);
    for (final (age, amharic) in [
      (AgeBand.toddler, false),
      (AgeBand.preschool, true),
      (AgeBand.earlyReader, false),
      (AgeBand.earlyReader, true),
    ]) {
      await tester.binding.setSurfaceSize(
          amharic && age == AgeBand.earlyReader
              ? const Size(1024, 1000)
              : const Size(390, 920));
      final repository = SqliteProfileRepository(sqlite3.openInMemory());
      addTearDown(repository.close);
      final profile =
          ChildProfile(id: 'capture-word-explorer', ageBand: age);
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
      final suffix = '${age.name}-${amharic ? 'am' : 'en'}';
      await save('word-home-$suffix');
      await tap('life-shortcut-language');
      await save('word-map-$suffix');
      final mission = age == AgeBand.earlyReader
          ? languageMissions.last
          : languageMissions.first;
      await tap('life-mission-${mission.id.name}');
      await save('word-question-$suffix');
      final steps = mission.stepsFor(age);
      for (var i = 0; i < steps.length; i++) {
        if (i != 0) await tap('life-next');
        await tap('life-choice-${steps[i].correct.name}');
      }
      await save('word-complete-$suffix');
      expect((await repository.evidenceSummary(profile.id)).lifePlay.stars, 7);
      expect((await repository.evidenceSummary(profile.id)).lifePlay.completed,
          contains(mission.id));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
}
