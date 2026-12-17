import 'dart:io';
import 'dart:ui' as ui;
import 'package:fidel_kids/app.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  testWidgets('capture rendered design', (tester) async {
    for (final entry in {
      'Nunito': [
        'Nunito.ttf',
        'Nunito-600.ttf',
        'Nunito-700.ttf',
        'Nunito-800.ttf',
        'Nunito-900.ttf'
      ],
      'NotoSansEthiopic': ['NotoSansEthiopic.ttf', 'NotoSansEthiopic-700.ttf']
    }.entries) {
      final loader = FontLoader(entry.key);
      for (final asset in entry.value) {
        loader.addFont(rootBundle.load('assets/fonts/$asset'));
      }
      await loader.load();
    }
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repository.close);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWith((ref) async => repository)
          ],
          child: const FidelKidsApp(),
        )));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (final name in ['buna', 'tera', 'anbessa']) {
        await precacheImage(AssetImage('assets/mascots/$name.webp'),
            tester.element(find.byType(MaterialApp)));
      }
    });
    await tester.pumpAndSettle();
    final directory = Directory('../design/previews')
      ..createSync(recursive: true);
    Future<void> save(String name) async {
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final snapshot =
          (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
      final bytes = await tester
          .runAsync(() => snapshot.toByteData(format: ui.ImageByteFormat.png));
      await tester.runAsync(() async => File('${directory.path}/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List()));
      snapshot.dispose();
    }

    await save('onboarding-welcome-tablet');
    await tester.binding.setSurfaceSize(const Size(320, 740));
    await tester.pumpAndSettle();
    await save('onboarding-welcome-phone');
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    await tester.pumpAndSettle();
    Future<void> choose(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await choose('Continue');
    await save('onboarding-grown-up');
    await choose('12');
    await choose('Continue');
    await choose('Ages 4–5');
    await save('onboarding-age');
    await choose('Continue');
    await choose('Tera');
    await save('onboarding-companion');
    await choose('Buna');
    await choose('Let’s explore');
    expect((await repository.load()).length, 1);
    await save('home-tablet');
    await tester.tap(find.text('Learn'));
    await tester.pumpAndSettle();
    await save('letter-garden');
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    await save('reading-studio');
    await tester.tap(find.text('Build this word'));
    await tester.pumpAndSettle();
    for (final letter in ['ማ', 'ር']) {
      final tile = find.widgetWithText(OutlinedButton, letter);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Word complete!'));
    await tester.pumpAndSettle();
    await save('word-complete');
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    await save('play-studio');
    await tester.tap(find.text('Let’s play'));
    await tester.pumpAndSettle();
    for (var question = 0; question < 5; question++) {
      final target = tester
          .widget<Text>(find.descendant(
            of: find.byType(AnimatedSwitcher),
            matching: find.byType(Text),
          ))
          .data!;
      final choice = find.widgetWithText(OutlinedButton, target);
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      if (question < 4) {
        await tester.ensureVisible(find.text('Next'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
    }
    await save('happy-finish');
    await tester.tap(find.text('Family profiles'));
    await tester.pumpAndSettle();
    await save('family-space');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await save('home-phone');
  });
}
