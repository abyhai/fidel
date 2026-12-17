import 'dart:io';
import 'dart:ui' as ui;
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reproduces the web icons from the existing in-app mark and bundled font.
/// Run from mobile: flutter test tool/export_brand_assets_test.dart
void main() {
  testWidgets('export current Fidel brand for browser icons', (tester) async {
    final loader = FontLoader('NotoSansEthiopic')
      ..addFont(rootBundle.load('assets/fonts/NotoSansEthiopic-700.ttf'));
    await loader.load();

    Future<void> export(int dimension, String path,
        {bool maskable = false}) async {
      final size = dimension.toDouble();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final bounds = Rect.fromLTWH(0, 0, size, size);
      final paint = Paint()..color = FidelColors.primary;
      if (maskable) {
        canvas.drawRect(bounds, paint);
      } else {
        canvas.drawRRect(
            RRect.fromRectAndRadius(bounds, Radius.circular(size * .25)),
            paint);
      }
      final glyph = TextPainter(
        text: TextSpan(
            text: 'ፊ',
            style: TextStyle(
              fontFamily: 'NotoSansEthiopic',
              fontWeight: FontWeight.w700,
              fontSize: size * .58,
              height: 1.15,
              color: FidelColors.gold,
            )),
        textDirection: TextDirection.ltr,
      )..layout();
      glyph.paint(
          canvas, Offset((size - glyph.width) / 2, (size - glyph.height) / 2));
      final picture = recorder.endRecording();
      final snapshot =
          (await tester.runAsync(() => picture.toImage(dimension, dimension)))!;
      final bytes = await tester
          .runAsync(() => snapshot.toByteData(format: ui.ImageByteFormat.png));
      final file = File(path);
      await tester.runAsync(() async {
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
      });
      snapshot.dispose();
      picture.dispose();
    }

    await export(32, 'web/favicon.png');
    for (final size in [192, 512]) {
      await export(size, 'web/icons/Icon-$size.png');
      await export(size, 'web/icons/Icon-maskable-$size.png', maskable: true);
    }
  });
}
