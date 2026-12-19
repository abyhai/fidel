@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets('capture actual localized Family, reading feedback and reference',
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
      for (final font in family.value) {
        loader.addFont(rootBundle.load('assets/fonts/$font'));
      }
      await loader.load();
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final directory = Directory('../design/previews/phase-14')
      ..createSync(recursive: true);
    for (final am in [false, true]) {
      final strings = FidelStrings(am);
      final repo = await readyJourneyRepository(amharic: am);
      final key = GlobalKey();
      final size = am ? const Size(320, 1000) : const Size(1100, 900);
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: journeyApp(repo,
              child: MediaQuery(
                  data: MediaQueryData(
                      size: size,
                      textScaler: TextScaler.linear(am ? 2 : 1),
                      disableAnimations: true),
                  child: const FidelKidsApp()))));
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(target, 180,
              scrollable: find.byType(Scrollable).last);
        }
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> save(String name) async {
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final snapshot =
            (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
        final bytes = await tester.runAsync(
            () => snapshot.toByteData(format: ui.ImageByteFormat.png));
        await tester.runAsync(() => File(
                '${directory.path}/$name-${am ? 'am-phone-2x' : 'en-tablet'}.png')
            .writeAsBytes(bytes!.buffer.asUint8List()));
        snapshot.dispose();
      }

      await tap(am
          ? find.byTooltip(strings.message('nav.family_profiles'))
          : find.text(strings.message('nav.family_profiles')));
      await save('family');
      await tap(find.byType(BackButton));
      await tap(find.text(strings.read).last);
      await tap(find.text(am ? 'ቃሉን ሥራ' : 'Build this word'));
      await tap(find.widgetWithText(OutlinedButton, 'ር'));
      final feedback = find.text(strings.message('s_673ab0b30a8f'));
      await tester.ensureVisible(feedback);
      await tester.pumpAndSettle();
      expect(
          MediaQuery.textScalerOf(tester.element(find.byType(ReadingScreen)))
              .scale(10),
          am ? 20 : 10);
      await save('reading-feedback');
      await tap(find.text(strings.learn).last);
      final note = find.text(strings.message('library.reference_note'));
      if (note.evaluate().isEmpty) {
        await tester.scrollUntilVisible(note, 180,
            scrollable: find.byType(Scrollable).last);
      }
      await tester.ensureVisible(note);
      await tester.pumpAndSettle();
      await save('library-reference');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });
}
