@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:fidel_kids/core/design/mascot.dart';
import 'package:fidel_kids/features/home/adventure_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets('capture responsive Home with bundled fonts and original art',
      (tester) async {
    for (final family in {
      'Nunito': [
        'Nunito.ttf',
        'Nunito-600.ttf',
        'Nunito-700.ttf',
        'Nunito-800.ttf',
        'Nunito-900.ttf',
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
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final directory = Directory('build/home-layout-captures')
      ..createSync(recursive: true);
    for (final sample in [
      (name: 'en-phone', size: const Size(390, 844), am: false, scale: 1.0),
      (name: 'en-tablet', size: const Size(1024, 768), am: false, scale: 1.0),
      (name: 'en-desktop', size: const Size(1440, 1000), am: false, scale: 1.0),
      (name: 'am-phone-2x', size: const Size(320, 900), am: true, scale: 2.0),
      (
        name: 'am-landscape-2x',
        size: const Size(1000, 360),
        am: true,
        scale: 2.0
      ),
    ]) {
      await tester.binding.setSurfaceSize(sample.size);
      tester.platformDispatcher.textScaleFactorTestValue = sample.scale;
      final repository = await readyJourneyRepository(amharic: sample.am);
      final key = GlobalKey();
      await tester
          .pumpWidget(RepaintBoundary(key: key, child: journeyApp(repository)));
      await tester.pumpAndSettle();
      final homeContext = tester.element(find.byType(AdventureHome));
      await tester.runAsync(() => Future.wait([
            for (final mascot in FidelMascot.values)
              precacheImage(AssetImage('assets/mascots/${mascot.name}.webp'),
                  homeContext),
          ]));
      await tester.pumpAndSettle();
      Future<void> save(String section) async {
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final snapshot =
            (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
        final bytes = await tester.runAsync(
            () => snapshot.toByteData(format: ui.ImageByteFormat.png));
        await tester.runAsync(() =>
            File('${directory.path}/${sample.name}-$section.png')
                .writeAsBytes(bytes!.buffer.asUint8List()));
        snapshot.dispose();
      }

      await save('welcome');
      final letters = find.byKey(const ValueKey('home-world-letters'));
      await tester.scrollUntilVisible(letters, 200,
          scrollable: find.descendant(
              of: find.byType(AdventureHome),
              matching: find.byType(Scrollable)));
      await tester.ensureVisible(letters);
      await tester.pumpAndSettle();
      await save('learning');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
