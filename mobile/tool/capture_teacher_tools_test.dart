@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/features/teacher/teacher_screen.dart';

import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets('capture teacher starting points and draft reference bilingually',
      (tester) async {
    for (final family in {
      'Nunito': ['Nunito.ttf', 'Nunito-700.ttf', 'Nunito-800.ttf'],
      'NotoSansEthiopic': ['NotoSansEthiopic.ttf', 'NotoSansEthiopic-700.ttf']
    }.entries) {
      final loader = FontLoader(family.key);
      for (final asset in family.value) {
        loader.addFont(rootBundle.load('assets/fonts/$asset'));
      }
      await loader.load();
    }
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final directory = Directory('../design/previews/phase-13-teacher')
      ..createSync(recursive: true);
    for (final am in [false, true]) {
      final repo = await readyJourneyRepository(amharic: am);
      final container = ProviderContainer(overrides: [
        learningRepositoryOpenerProvider.overrideWithValue(() async => repo)
      ]);
      addTearDown(container.dispose);
      final key = GlobalKey();
      Widget host(Widget child) => RepaintBoundary(
          key: key,
          child: UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: fidelTheme(),
                  builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(am ? 2 : 1),
                          disableAnimations: true),
                      child: child!),
                  home: child)));
      await tester.binding
          .setSurfaceSize(am ? const Size(320, 1000) : const Size(1100, 900));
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

      await tester.pumpWidget(host(const TeacherScreen()));
      await tester.pumpAndSettle();
      await save(am ? 'teacher-am-phone-2x' : 'teacher-en-tablet');
      await tester.pumpWidget(host(const TeacherScreen()));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.text(am
              ? 'የፊደል ማጣቀሻና የመቅጃ ወረቀቶች'
              : 'Letter reference and copy sheets'),
          240);
      await tester.pumpAndSettle();
      await save(am ? 'reference-am-phone-2x' : 'reference-en-tablet');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });
}
