@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/features/adventure/adventure_screen.dart';
import '../test/support/journey_app_fixture.dart';
import '../test/support/adventure_fixture.dart';

void main() {
  testWidgets(
      'capture real-font adventure map and deterministic earned collection',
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
    final directory = Directory('../design/previews/adventure-layout')
      ..createSync(recursive: true);
    for (final amharic in [false, true]) {
      await tester.binding.setSurfaceSize(
          amharic ? const Size(320, 900) : const Size(2560, 1440));
      final repository = await readyJourneyRepository(amharic: amharic);
      for (var i = 0; i < 1; i++) {
        await completeAdventure(repository, 'test-explorer',
            kind: [
              LearningActivityKind.personalizedPractice,
              LearningActivityKind.familyTrain,
              LearningActivityKind.wordBuilder
            ][i % 3]);
      }
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: journeyApp(repository,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: fidelTheme(),
                  builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(amharic ? 2 : 1),
                          disableAnimations: true),
                      child: child!),
                  home: AdventureScreen(amharic: amharic)))));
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

      await save(amharic ? 'quests-am-phone-2x' : 'quests-en-desktop');
      if (!amharic) {
        final trail = find.text('Your trail · 1 / 4 treasures');
        await tester.scrollUntilVisible(trail, 180);
        await Scrollable.ensureVisible(tester.element(trail), alignment: 0);
        await tester.pumpAndSettle();
        await save('trail-en-desktop');
      }
      final collection =
          find.text(amharic ? 'የስጦታ ደሴት ስብስብ' : 'Treasure Island collection');
      await tester.scrollUntilVisible(collection, 180);
      await Scrollable.ensureVisible(tester.element(collection), alignment: 0);
      await tester.pumpAndSettle();
      await save(amharic ? 'collection-am-phone-2x' : 'collection-en-desktop');
      final summary = await repository.evidenceSummary('test-explorer');
      expect(
          summary.activities.values
              .fold<int>(0, (s, row) => s + row.completedSessions),
          1);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
