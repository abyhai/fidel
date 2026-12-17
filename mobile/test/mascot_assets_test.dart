import 'dart:ui' as ui;
import 'package:fidel_kids/core/design/mascot.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final mascot in FidelMascot.values) {
    test('bundled ${mascot.name} artwork decodes', () async {
      final bytes = await rootBundle.load('assets/mascots/${mascot.name}.webp');
      final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
      try {
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThan(0));
        expect(frame.image.height, greaterThan(0));
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    });
  }
}
