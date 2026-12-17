import 'package:fidel_kids/core/design/mascot.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/features/home/adventure_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in [const Size(320, 640), const Size(1024, 768)]) {
    testWidgets('adventure dashboard at ${size.width}', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      int? destination;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: AdventureHome(
        strings: const FidelStrings(false), onSelect: (value) => destination = value,
      ))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(MascotImage), findsWidgets);
      await tester.tap(find.text('Explore Fidel'));
      expect(destination, 1);
      await tester.ensureVisible(find.text('Magic Market'));
      await tester.tap(find.text('Magic Market'));
      expect(destination, 2);
      await tester.ensureVisible(find.text('Story Forest'));
      await tester.tap(find.text('Story Forest'));
      expect(destination, 3);
      expect(tester.takeException(), isNull);
    });
  }
}
