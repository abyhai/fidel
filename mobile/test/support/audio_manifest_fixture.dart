import 'package:fidel_kids/core/audio/audio_manifest.dart';
import 'package:fidel_kids/core/curriculum/curriculum_metadata.dart';
import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';

/// Synthetic review records for tests only. No speaker, approval, recording or
/// playable media is supplied by this fixture or the compiled empty manifest.
AudioManifestEntry fixtureAudioEntry(
    {String glyph = 'ሀ',
    String? path,
    String? hash,
    int byteLength = 834,
    CurriculumReviewStatus status = CurriculumReviewStatus.approved,
    Iterable<AudioReviewEvidence>? evidence}) {
  final codePoint = glyph.runes.single;
  final reference = CurriculumItemReference(
    curriculumVersion: VersionedFidelCatalog.currentVersion,
    kind: CurriculumItemKind.glyph,
    itemId: VersionedFidelCatalog.glyphId(codePoint),
  );
  final digest = hash ?? List.filled(64, 'a').join();
  return AudioManifestEntry(
    assetId: AudioManifestEntry.idFor(reference),
    glyphReference: reference,
    contentVersion: AudioManifest.currentVersion,
    bundledAssetPath:
        path ?? 'assets/audio/fidel/${codePoint.toRadixString(16)}.mp3',
    sha256: digest,
    byteLength: byteLength,
    status: status,
    provenance: const [
      CurriculumProvenance(
          sourceId: 'fixture-source',
          sourceReference: 'test-fixture-only',
          sourceRevision: 'fixture-1')
    ],
    reviewEvidence: evidence ??
        [
          for (final role in AudioReviewRole.values)
            AudioReviewEvidence(
                evidenceId: 'fixture-${role.name}',
                role: role,
                reviewerId: 'fixture-reviewer',
                evidenceReference: 'test-fixture-only',
                contentVersion: AudioManifest.currentVersion,
                assetSha256: digest,
                reviewedAt: DateTime.utc(2026, 1, 1))
        ],
  );
}

AudioBundleInventory fixtureAudioInventory(
        Iterable<AudioManifestEntry> entries) =>
    AudioBundleInventory(contentVersion: AudioManifest.currentVersion, assets: [
      for (final entry in entries)
        AudioBundledAsset(
            bundledAssetPath: entry.bundledAssetPath,
            sha256: entry.sha256,
            byteLength: entry.byteLength,
            format: entry.format),
    ]);

PlayableAudio fixturePlayableAudio({String glyph = 'ሀ'}) {
  final entry = fixtureAudioEntry(glyph: glyph);
  final manifest = AudioManifest(
      contentVersion: AudioManifest.currentVersion, entries: [entry]);
  return manifest.resolveGlyph(entry.glyphReference,
      bundle: fixtureAudioInventory([entry]))!;
}
