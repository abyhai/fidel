@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/design/fidel_status_panel.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets(
      'capture selection feedback and short-screen retry in both languages',
      (tester) async {
    for (final family in {
      'Nunito': [
        'Nunito.ttf',
        'Nunito-600.ttf',
        'Nunito-700.ttf',
        'Nunito-800.ttf',
        'Nunito-900.ttf'
      ],
      'NotoSansEthiopic': ['NotoSansEthiopic.ttf', 'NotoSansEthiopic-700.ttf']
    }.entries) {
      final loader = FontLoader(family.key);
      for (final asset in family.value) {
        loader.addFont(rootBundle.load('assets/fonts/$asset'));
      }
      await loader.load();
    }
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final directory = Directory('../design/previews/phase-12')
      ..createSync(recursive: true);
    for (final am in [false, true]) {
      final repo = await readyJourneyRepository(amharic: am);
      final key = GlobalKey();
      Widget host(Widget child) => RepaintBoundary(
          key: key,
          child: journeyApp(repo,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: fidelTheme(),
                  builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(am ? 2 : 1),
                          disableAnimations: true),
                      child: child!),
                  home: Scaffold(body: child))));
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

      await tester.binding
          .setSurfaceSize(am ? const Size(320, 900) : const Size(1100, 900));
      await tester.pumpWidget(host(GameScreen(amharic: am)));
      await tester.pumpAndSettle();
      final selected = find.text(am ? '3 ምርጫዎች' : '3 choices');
      await tester.scrollUntilVisible(selected, 180);
      await tester.ensureVisible(selected);
      await tester.pumpAndSettle();
      await save(am ? 'choices-am-phone-2x' : 'choices-en-tablet');
      // A different subtree key retains this fixture's one repository connection.
      await tester.binding.setSurfaceSize(const Size(800, 320));
      await tester.pumpWidget(host(FidelStatusPanel(
          message: am
              ? 'ሪፖርቱን መክፈት አልተቻለም። የተቀመጠው እድገት አልተሰረዘም።'
              : 'The report could not be opened. Your saved progress has not been reset.',
          action: FilledButton(
              onPressed: () {},
              child: Text(am ? 'ሪፖርቱን እንደገና ክፈት' : 'Retry report')))));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.text(am ? 'ሪፖርቱን እንደገና ክፈት' : 'Retry report'), 100);
      await tester.pumpAndSettle();
      await save(am ? 'status-am-landscape-2x' : 'status-en-landscape');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
