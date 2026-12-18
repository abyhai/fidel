@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:fidel_kids/features/games/presentation/game_adventure_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test/support/game_lifecycle_widget_fixture.dart';

const _captureKey = ValueKey('discovery-capture');

Future<void> _loadBundledFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json'))
      as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List<dynamic>)
        .cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _saveCapture(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_captureKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Capture did not produce PNG bytes');
      final file = File(
          'build/phase07-discovery-integration-validation/captures/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    } finally {
      image.dispose();
    }
  });
}

void main() {
  setUpAll(_loadBundledFonts);

  for (final amharic in [false, true]) {
    for (final wide in [false, true]) {
      final language = amharic ? 'am' : 'en';
      final viewport = wide ? 'wide' : '320-2x';
      testWidgets('real-font Play discovery $language $viewport', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = wide
            ? const Size(1280, 900)
            : const Size(320, 740);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final fixture = await LifecycleWidgetFixture.create(amharic: amharic);
        try {
          await tester.pumpWidget(UncontrolledProviderScope(
              container: fixture.container,
              child: RepaintBoundary(
                  key: _captureKey,
                  child: MaterialApp(
                      debugShowCheckedModeBanner: false,
                      theme: fidelTheme(),
                      builder: (context, content) => MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                              disableAnimations: true,
                              textScaler: TextScaler.linear(wide ? 1 : 2)),
                          child: content!),
                      home: Scaffold(body: GameScreen(amharic: amharic))))));
          await tester.pumpAndSettle();
          final heading = find.text(
              amharic ? 'ተጨማሪ ጨዋታዎች' : 'Pick another adventure');
          final scrollable = find.byType(Scrollable).first;
          if (heading.evaluate().isEmpty) {
            await tester.scrollUntilVisible(heading, 180,
                scrollable: scrollable);
          }
          await Scrollable.ensureVisible(tester.element(heading), alignment: 0);
          await tester.pumpAndSettle();
          final grid = tester.widget<GameAdventureGrid>(
              find.byType(GameAdventureGrid));
          expect(grid.catalog.adventures.map((entry) => entry.definitionId),
              ['family-train', 'personalized-practice']);
          expect(find.byKey(const ValueKey('game-adventure-family-train')),
              findsOneWidget);
          expect(
              find.byKey(const ValueKey(
                  'game-adventure-personalized-practice')),
              findsOneWidget);
          expect(fixture.sessionCount, 0);
          expect(fixture.rounds, isEmpty);
          for (final id in ['learnerA', 'learnerB']) {
            expect((await fixture.repository.evidenceSummary(id)).activities,
                isEmpty);
          }
          expect(tester.takeException(), isNull);
          await _saveCapture(tester, 'play-menu-$language-$viewport');
          expect(fixture.sessionCount, 0);
          expect(fixture.rounds, isEmpty);
        } finally {
          await fixture.close(tester);
        }
      });
    }
  }
}
