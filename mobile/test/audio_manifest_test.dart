import 'package:fidel_kids/core/audio/audio_manifest.dart';
import 'package:fidel_kids/core/audio/pronunciation_catalog.dart';
import 'package:fidel_kids/core/curriculum/curriculum_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/audio_manifest_fixture.dart';

void main() {
  test(
      'compiled audio manifest/inventory are empty; 231 recording paths remain stable',
      () {
    expect(AudioManifest.current.entries, isEmpty);
    expect(AudioBundleInventory.current.assets, isEmpty);
    expect(PronunciationCatalog.approved, isEmpty);
    final plan = PronunciationCatalog.recordingPlan;
    expect(plan, hasLength(231));
    expect(plan.values.toSet(), hasLength(231));
    expect(plan['ሀ'], 'assets/audio/fidel/1200.mp3');
    expect(plan['ፖ'], 'assets/audio/fidel/1356.mp3');
    for (final glyph in plan.keys) {
      expect(const PronunciationCatalog().playableFor(glyph), isNull);
    }
    expect(() => plan.clear(), throwsUnsupportedError);
  });

  test(
      'strict JSON roundtrip preserves references, rights and exact-byte review records',
      () {
    final entry = fixtureAudioEntry();
    final manifest = AudioManifest(
        contentVersion: AudioManifest.currentVersion, entries: [entry]);
    expect(
        AudioManifest.fromJson(manifest.toJson()).toJson(), manifest.toJson());
    final inventory = fixtureAudioInventory([entry]);
    expect(AudioBundleInventory.fromJson(inventory.toJson()).toJson(),
        inventory.toJson());
    expect(manifest.toJson()['schemaVersion'], '1');
    expect(entry.toJson()['language'], 'am');
    expect(entry.reviewEvidence.map((item) => item.role).toSet(),
        AudioReviewRole.values.toSet());
  });

  test(
      'only approved and matching bundled facts produce a typed playable descriptor',
      () {
    final entry = fixtureAudioEntry();
    final manifest = AudioManifest(
        contentVersion: AudioManifest.currentVersion, entries: [entry]);
    final playable = manifest.resolveGlyph(entry.glyphReference,
        bundle: fixtureAudioInventory([entry]))!;
    expect(playable.assetId, 'fidel.audio.glyph.u1200.am');
    expect(playable.glyphReference, entry.glyphReference);
    expect(playable.bundledAssetPath, entry.bundledAssetPath);
    expect(playable.sha256, entry.sha256);
    expect(playable.contentVersion, AudioManifest.currentVersion);
    expect(playable.purpose, AudioPurpose.narration);
  });

  test(
      'draft content stays unavailable even with complete fixture evidence and bundle facts',
      () {
    final draft = fixtureAudioEntry(status: CurriculumReviewStatus.draft);
    final manifest = AudioManifest(
        contentVersion: AudioManifest.currentVersion, entries: [draft]);
    expect(
        manifest.resolveGlyph(draft.glyphReference,
            bundle: fixtureAudioInventory([draft])),
        isNull);
    expect(
        fixtureAudioEntry(status: CurriculumReviewStatus.draft, evidence: [])
            .reviewEvidence,
        isEmpty);
  });

  test('each approved recording requires all four explicit evidence roles', () {
    final entry = fixtureAudioEntry();
    for (final missing in AudioReviewRole.values) {
      expect(
          () => fixtureAudioEntry(
              evidence:
                  entry.reviewEvidence.where((item) => item.role != missing)),
          throwsFormatException,
          reason: missing.name);
    }
    expect(() => fixtureAudioEntry(evidence: []), throwsFormatException);
  });

  test(
      'review evidence cannot survive changed bytes, snapshot or duplicate evidence identity',
      () {
    final json = fixtureAudioEntry().toJson();
    final evidence = List<Map<String, Object?>>.from(
        (json['reviewEvidence']! as List)
            .map((value) => Map<String, Object?>.from(value as Map)));
    for (final patch in [
      {'assetSha256': List.filled(64, 'b').join()},
      {'contentVersion': 'fidel-audio-2'},
      {'reviewerId': ''},
      {'evidenceReference': ' '},
      {'evidenceId': ' '},
    ]) {
      expect(
          () => AudioManifestEntry.fromJson({
                ...json,
                'reviewEvidence': [
                  {...evidence.first, ...patch},
                  ...evidence.skip(1),
                ]
              }),
          throwsFormatException);
    }
    expect(
        () => AudioManifestEntry.fromJson({
              ...json,
              'reviewEvidence': [
                ...evidence,
                evidence.first,
              ]
            }),
        throwsFormatException);
    final first = fixtureAudioEntry().reviewEvidence.first;
    expect(
        () => AudioReviewEvidence(
            evidenceId: first.evidenceId,
            role: first.role,
            reviewerId: first.reviewerId,
            evidenceReference: first.evidenceReference,
            contentVersion: first.contentVersion,
            assetSha256: first.assetSha256,
            reviewedAt: DateTime(2026)),
        throwsFormatException);
  });

  test('provenance requires explicit revision, source and unique identity', () {
    final json = fixtureAudioEntry().toJson();
    final source =
        Map<String, Object?>.from((json['provenance']! as List).single as Map);
    for (final records in [
      [],
      [source, source],
      [
        {...source, 'sourceRevision': ''}
      ],
      [
        {...source, 'sourceReference': ' '}
      ],
      [
        {...source, 'sourceId': ''}
      ]
    ]) {
      expect(
          () => AudioManifestEntry.fromJson({...json, 'provenance': records}),
          throwsFormatException);
    }
  });

  test('duplicate IDs, glyph references and asset paths fail closed', () {
    final first = fixtureAudioEntry();
    for (final other in [
      first,
      fixtureAudioEntry(path: 'assets/audio/fidel/other.mp3'),
      fixtureAudioEntry(glyph: 'ሁ', path: first.bundledAssetPath)
    ]) {
      expect(
          () => AudioManifest(
              contentVersion: AudioManifest.currentVersion,
              entries: [first, other]),
          throwsFormatException);
    }
  });

  test(
      'only existing stable glyphs with their derived audio IDs may be targeted',
      () {
    final json = fixtureAudioEntry().toJson();
    final reference = Map<String, Object?>.from(json['glyphReference']! as Map);
    for (final patch in [
      {'itemId': 'fidel.glyph.u1207'},
      {'curriculumVersion': 'fidel-core-2'},
      {'kind': 'family', 'itemId': 'fidel.family.u1200'},
    ]) {
      expect(
          () => AudioManifestEntry.fromJson({
                ...json,
                'glyphReference': {...reference, ...patch}
              }),
          throwsFormatException);
    }
    expect(
        () => AudioManifestEntry.fromJson(
            {...json, 'assetId': 'fidel.audio.glyph.u1201.am'}),
        throwsFormatException);
    for (final purpose in ['effects', 'music']) {
      expect(() => AudioManifestEntry.fromJson({...json, 'purpose': purpose}),
          throwsFormatException);
    }
  });

  test(
      'URLs, traversal, encodings and noncanonical MP3 asset paths are rejected',
      () {
    for (final path in [
      'https://example.com/1200.mp3',
      'http://example.com/1200.mp3',
      '/assets/audio/fidel/1200.mp3',
      'assets/audio/../1200.mp3',
      'assets/audio/%2e%2e/1200.mp3',
      'assets/audio/fidel/%31%32%30%30.mp3',
      r'assets\audio\fidel\1200.mp3',
      'assets/audio//1200.mp3',
      'assets/audio/.private/1200.mp3',
      'assets/audio/fidel/1200.MP3',
      'assets/audio/fidel/1200.mp3?x=1',
      'assets/audio/fidel/1200.mp3#part',
      'assets/audio/fidel/my clip.mp3',
      'assets/audio/fidel/ሀ.mp3',
      'assets/audio/fidel/1200.mp3\n',
      'assets/audio/fidel/1200.wav',
    ]) {
      expect(() => fixtureAudioEntry(path: path), throwsFormatException,
          reason: path);
    }
  });

  test('hash, format and finite integral size metadata are strict on VM and JS',
      () {
    final json = fixtureAudioEntry().toJson();
    for (final hash in [
      '',
      'abc',
      List.filled(64, 'A').join(),
      List.filled(65, 'a').join()
    ]) {
      expect(() => AudioManifestEntry.fromJson({...json, 'sha256': hash}),
          throwsFormatException);
    }
    expect(() => AudioManifestEntry.fromJson({...json, 'format': 'wav'}),
        throwsFormatException);
    for (final value in [
      0,
      -1,
      1.5,
      double.nan,
      double.infinity,
      9007199254740992,
      '834',
      true
    ]) {
      expect(() => AudioManifestEntry.fromJson({...json, 'byteLength': value}),
          throwsFormatException);
    }
    expect(
        AudioManifestEntry.fromJson({...json, 'byteLength': 834.0}).byteLength,
        834);
  });

  test('all wire versions require exact String 1, including nested references',
      () {
    final entry = fixtureAudioEntry();
    final manifest = AudioManifest(
        contentVersion: AudioManifest.currentVersion, entries: [entry]);
    final inventory = fixtureAudioInventory([entry]);
    for (final version in <Object?>[1, 1.0, true, null, '01', '2']) {
      expect(
          () => AudioManifest.fromJson(
              {...manifest.toJson(), 'schemaVersion': version}),
          throwsFormatException);
      expect(
          () => AudioManifestEntry.fromJson(
              {...entry.toJson(), 'schemaVersion': version}),
          throwsFormatException);
      expect(
          () => AudioReviewEvidence.fromJson({
                ...entry.reviewEvidence.first.toJson(),
                'schemaVersion': version
              }),
          throwsFormatException);
      expect(
          () => AudioBundleInventory.fromJson(
              {...inventory.toJson(), 'schemaVersion': version}),
          throwsFormatException);
      expect(
          () => AudioBundledAsset.fromJson({
                ...inventory.assets.values.single.toJson(),
                'schemaVersion': version
              }),
          throwsFormatException);
      expect(
          () => AudioManifestEntry.fromJson({
                ...entry.toJson(),
                'glyphReference': {
                  ...entry.glyphReference.toJson(),
                  'schemaVersion': version,
                }
              }),
          throwsFormatException);
    }
  });

  test(
      'unknown fields, future content and unapproved target kinds are rejected',
      () {
    final entry = fixtureAudioEntry();
    final manifest = AudioManifest.current.toJson();
    expect(() => AudioManifest.fromJson({...manifest, 'extra': true}),
        throwsFormatException);
    expect(
        () => AudioManifest.fromJson(
            {...manifest, 'contentVersion': 'fidel-audio-2'}),
        throwsFormatException);
    expect(
        () =>
            AudioManifestEntry.fromJson({...entry.toJson(), 'language': 'en'}),
        throwsFormatException);
    expect(
        () => AudioManifestEntry.fromJson(
            {...entry.toJson(), 'text': 'unapproved'}),
        throwsFormatException);
    for (final kind in ['word', 'instruction', 'phrase', 'sentence', 'story']) {
      expect(
          () => AudioManifestEntry.fromJson(
              {...entry.toJson(), 'targetKind': kind}),
          throwsFormatException);
    }
    for (final field in ['provenance', 'reviewEvidence']) {
      expect(() => AudioManifestEntry.fromJson({...entry.toJson(), field: {}}),
          throwsFormatException);
    }
  });

  test(
      'missing or mismatched build inventory never activates approved metadata',
      () {
    final entry = fixtureAudioEntry();
    final manifest = AudioManifest(
        contentVersion: AudioManifest.currentVersion, entries: [entry]);
    expect(
        manifest.resolveGlyph(entry.glyphReference,
            bundle: AudioBundleInventory.current),
        isNull);
    for (final asset in [
      AudioBundledAsset(
          bundledAssetPath: entry.bundledAssetPath,
          sha256: List.filled(64, 'b').join(),
          byteLength: entry.byteLength),
      AudioBundledAsset(
          bundledAssetPath: entry.bundledAssetPath,
          sha256: entry.sha256,
          byteLength: entry.byteLength + 1),
    ]) {
      expect(
          manifest.resolveGlyph(entry.glyphReference,
              bundle: AudioBundleInventory(
                  contentVersion: AudioManifest.currentVersion,
                  assets: [asset])),
          isNull);
    }
    final asset = fixtureAudioInventory([entry]).assets.values.single;
    expect(
        () => AudioBundleInventory(
            contentVersion: AudioManifest.currentVersion,
            assets: [asset, asset]),
        throwsFormatException);
  });

  test('all content, evidence and inventory collections are immutable copies',
      () {
    final entry = fixtureAudioEntry();
    final source = [entry];
    final manifest = AudioManifest(
        contentVersion: AudioManifest.currentVersion, entries: source);
    source.clear();
    expect(manifest.entries, hasLength(1));
    expect(() => manifest.entries.clear(), throwsUnsupportedError);
    expect(() => entry.provenance.clear(), throwsUnsupportedError);
    expect(() => entry.reviewEvidence.clear(), throwsUnsupportedError);
    expect(() => fixtureAudioInventory([entry]).assets.clear(),
        throwsUnsupportedError);
  });
}
