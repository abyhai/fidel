import '../curriculum/fidel_catalog.dart';
import '../curriculum/curriculum_reference.dart';
import '../curriculum/versioned_fidel_catalog.dart';
import 'audio_manifest.dart';

class PronunciationCatalog {
  const PronunciationCatalog();

  /// Current compiled content and build-validated inventory are both empty.
  PlayableAudio? playableFor(String glyph) {
    if (glyph.runes.length != 1) return null;
    final reference = CurriculumItemReference(
      curriculumVersion: VersionedFidelCatalog.currentVersion,
      kind: CurriculumItemKind.glyph,
      itemId: VersionedFidelCatalog.glyphId(glyph.runes.single),
    );
    return AudioManifest.current
        .resolveGlyph(reference, bundle: AudioBundleInventory.current);
  }

  String? assetFor(String glyph) => playableFor(glyph)?.bundledAssetPath;
  static Map<String, String> get approved => Map.unmodifiable({
        for (final glyph in recordingPlan.keys)
          if (const PronunciationCatalog().assetFor(glyph)
              case final String path)
            glyph: path,
      });
  static Map<String, String> get recordingPlan => Map.unmodifiable({
        for (final family in FidelCatalog.families)
          for (final glyph in family.orders)
            glyph:
                'assets/audio/fidel/${glyph.codeUnitAt(0).toRadixString(16)}.mp3',
      });
}
