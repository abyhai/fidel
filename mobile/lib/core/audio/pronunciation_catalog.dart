import '../curriculum/fidel_catalog.dart';

class PronunciationCatalog {
  const PronunciationCatalog();
  // Only educator-approved, bundled recordings may be registered here.
  static const approved = <String, String>{};
  String? assetFor(String glyph) => approved[glyph];
  static Map<String, String> get recordingPlan => {
        for (final family in FidelCatalog.families)
          for (final glyph in family.orders)
            glyph:
                'assets/audio/fidel/${glyph.codeUnitAt(0).toRadixString(16)}.mp3',
      };
}
