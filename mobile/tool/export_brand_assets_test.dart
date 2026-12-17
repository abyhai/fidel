import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reproduces platform branding from the existing in-app mark and bundled font.
/// Run from mobile: flutter test tool/export_brand_assets_test.dart
void main() {
  testWidgets('export current Fidel brand for web and native platforms',
      (tester) async {
    final loader = FontLoader('NotoSansEthiopic')
      ..addFont(rootBundle.load('assets/fonts/NotoSansEthiopic-700.ttf'));
    await loader.load();

    final assets = <Map<String, Object>>[];
    Future<void> export(int dimension, String path,
        {bool maskable = false,
        bool foregroundOnly = false,
        bool opaque = false}) async {
      final size = dimension.toDouble();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final bounds = Rect.fromLTWH(0, 0, size, size);
      final paint = Paint()..color = FidelColors.primary;
      if (foregroundOnly) {
        // Android adaptive-icon foreground: only the mark, within its safe zone.
      } else if (maskable || opaque) {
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
      final data = (await tester.runAsync(() => snapshot.toByteData(
          format:
              opaque ? ui.ImageByteFormat.rawRgba : ui.ImageByteFormat.png)))!;
      final bytes = opaque
          ? _opaqueRgbPng(dimension, data.buffer.asUint8List())
          : data.buffer.asUint8List();
      final file = File(path);
      await tester.runAsync(() async {
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes);
      });
      assets.add({
        'path': path,
        'width': dimension,
        'height': dimension,
        'opaque': opaque,
        'sha256': sha256.convert(bytes).toString(),
      });
      snapshot.dispose();
      picture.dispose();
    }

    await export(32, 'web/favicon.png');
    for (final size in [192, 512]) {
      await export(size, 'web/icons/Icon-$size.png');
      await export(size, 'web/icons/Icon-maskable-$size.png', maskable: true);
    }

    if (Directory('android').existsSync()) {
      const densities = ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'];
      const launcherSizes = [48, 72, 96, 144, 192];
      const splashSizes = [144, 216, 288, 432, 576];
      for (var index = 0; index < densities.length; index++) {
        final density = densities[index];
        await export(launcherSizes[index],
            'android/app/src/main/res/mipmap-$density/ic_launcher.png');
        await export(splashSizes[index],
            'android/app/src/main/res/drawable-$density/fidel_splash.png');
      }
      await export(432,
          'android/app/src/main/res/drawable-nodpi/ic_launcher_foreground.png',
          foregroundOnly: true);
    }
    if (Directory('ios').existsSync()) {
      const iconDirectory = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      final catalog =
          jsonDecode(File('$iconDirectory/Contents.json').readAsStringSync())
              as Map;
      final exported = <String>{};
      for (final icon in catalog['images'] as List) {
        final filename = icon['filename'] as String;
        if (!RegExp(r'^[A-Za-z0-9@._-]+\.png$').hasMatch(filename)) {
          throw StateError('Invalid app-icon filename');
        }
        if (!exported.add(filename)) continue;
        final size = (icon['size'] as String).split('x');
        final scale =
            double.parse((icon['scale'] as String).replaceAll('x', ''));
        final width = double.parse(size[0]) * scale;
        final height = double.parse(size[1]) * scale;
        if (width != height || width != width.roundToDouble()) {
          throw StateError('App icons must be square with whole pixel sizes');
        }
        await export(width.round(), '$iconDirectory/$filename', opaque: true);
      }
      const launchDirectory = 'ios/Runner/Assets.xcassets/LaunchImage.imageset';
      await export(168, '$launchDirectory/LaunchImage.png');
      await export(336, '$launchDirectory/LaunchImage@2x.png');
      await export(504, '$launchDirectory/LaunchImage@3x.png');
    }
    assets.sort((a, b) => (a['path'] as String).compareTo(b['path'] as String));
    await tester.runAsync(() => File('tool/brand-assets.json')
            .writeAsString('${const JsonEncoder.withIndent('  ').convert({
              'schemaVersion': 1,
              'mark': 'ፊ',
              'font': 'assets/fonts/NotoSansEthiopic-700.ttf',
              'assets': assets,
            })}\n'));
  });
}

/// App Store icons must have no alpha channel, including a fully opaque one.
/// Encode the generated opaque canvas as a standard 8-bit RGB PNG (color type 2).
Uint8List _opaqueRgbPng(int size, Uint8List rgba) {
  final pixels = Uint8List(size * (1 + size * 3));
  var target = 0;
  for (var row = 0; row < size; row++) {
    pixels[target++] = 0; // PNG filter: none.
    for (var column = 0; column < size; column++) {
      final source = (row * size + column) * 4;
      if (rgba[source + 3] != 255) {
        throw StateError('App Store icon has a transparent pixel');
      }
      pixels[target++] = rgba[source];
      pixels[target++] = rgba[source + 1];
      pixels[target++] = rgba[source + 2];
    }
  }
  final header = ByteData(13)
    ..setUint32(0, size)
    ..setUint32(4, size)
    ..setUint8(8, 8)
    ..setUint8(9, 2);
  final output = BytesBuilder()
    ..add([137, 80, 78, 71, 13, 10, 26, 10])
    ..add(_pngChunk('IHDR', header.buffer.asUint8List()))
    ..add(_pngChunk('IDAT', ZLibEncoder().convert(pixels)))
    ..add(_pngChunk('IEND', const []));
  return output.takeBytes();
}

Uint8List _pngChunk(String type, List<int> data) {
  final payload = <int>[...ascii.encode(type), ...data];
  var crc = 0xffffffff;
  for (final byte in payload) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
    }
  }
  return (BytesBuilder()
        ..add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List())
        ..add(payload)
        ..add(
            (ByteData(4)..setUint32(0, crc ^ 0xffffffff)).buffer.asUint8List()))
      .takeBytes();
}
