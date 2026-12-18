@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets('capture production reading library and honest Story Forest gate',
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
    }.entries) {
      final loader = FontLoader(family.key);
      for (final file in family.value) {
        loader.addFont(rootBundle.load('assets/fonts/$file'));
      }
      await loader.load();
    }
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final directory = Directory('../design/previews/phase-09')
      ..createSync(recursive: true);
    for (final amharic in [false, true]) {
      await tester.binding.setSurfaceSize(
          amharic ? const Size(320, 740) : const Size(1100, 1000));
      final repository = await readyJourneyRepository(amharic: amharic);
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
          key: boundaryKey,
          child: journeyApp(repository,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: fidelTheme(),
                  builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(amharic ? 2 : 1),
                          disableAnimations: true),
                      child: child!),
                  home: Scaffold(body: ReadingScreen(amharic: amharic))))));
      await tester.pumpAndSettle();
      Future<void> save(String name) async {
        expect(tester.takeException(), isNull);
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final snapshot =
            (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
        final bytes = await tester.runAsync(
            () => snapshot.toByteData(format: ui.ImageByteFormat.png));
        await tester.runAsync(() => File('${directory.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List()));
        snapshot.dispose();
      }

      Future<void> tap(String label) async {
        final finder = find.text(label);
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(finder, 150);
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        expect(finder.hitTestable(), findsOneWidget);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(amharic ? 'ቃላትን እንመልከት' : 'Explore words');
      await save(amharic ? 'words-am-phone-2x' : 'words-en-tablet');
      await tap(amharic ? 'የታሪክ ጫካ' : 'Story Forest');
      await save(amharic ? 'forest-am-phone-2x' : 'forest-en-tablet');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
