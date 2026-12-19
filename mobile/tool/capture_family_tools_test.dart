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
import 'package:fidel_kids/features/profiles/backup_screen.dart';
import 'package:fidel_kids/features/profiles/learning_report_screen.dart';
import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets('capture actual backup and sparse-history report bilingually',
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
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final directory = Directory('../design/previews/phase-13')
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

      await tester.pumpWidget(host(const BackupScreen()));
      await tester.pumpAndSettle();
      await save(am ? 'backup-am-phone-2x' : 'backup-en-tablet');
      await tester.pumpWidget(
          host(const LearningReportScreen(profileId: 'test-explorer')));
      await tester.pumpAndSettle();
      await save(am ? 'report-start-am' : 'report-start-en');
      await tester.scrollUntilVisible(
          find.text(am
              ? 'ያለፉት ሰባት ቀናት · የተቀመጡ ምልከታዎች'
              : 'Last seven days · retained observations'),
          240);
      await tester.pumpAndSettle();
      await save(am ? 'history-am-phone-2x' : 'history-en-tablet');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });
}
