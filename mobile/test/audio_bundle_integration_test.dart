@TestOn('vm')
library;

import 'package:fidel_kids/core/audio/audio_manifest.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/validate_audio_assets.dart';

/// The pinned browser unit-test host does not provide Flutter asset delivery.
/// The identical real-bundle gate runs in actual Chrome/Edge application smoke;
/// the seven byte/inventory contracts remain in their browser test aggregate.
void main() {
  testWidgets(
      'actual generated bundle contains mascots and zero approved audio',
      (tester) async {
    final inventory = await tester.runAsync(() async {
      final generated = await AssetManifest.loadFromAssetBundle(rootBundle);
      final mascots = generated
          .listAssets()
          .where((path) => path.startsWith('assets/mascots/'))
          .toList();
      expect(mascots, isNotEmpty);
      expect(
          (await rootBundle.load(mascots.first)).lengthInBytes, greaterThan(0));
      return validateCurrentAudioBundle();
    });
    expect(inventory, isNotNull);
    expect(inventory!.assets, isEmpty);
    expect(inventory.toJson(), AudioBundleInventory.current.toJson());
    expect(AudioManifest.current.entries, isEmpty);
    // Zero recordings validates the gate, never media decoding or pronunciation.
  }, timeout: const Timeout(Duration(seconds: 30)));
}
