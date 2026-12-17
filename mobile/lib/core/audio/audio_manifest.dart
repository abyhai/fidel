import '../curriculum/curriculum_metadata.dart';
import '../curriculum/curriculum_reference.dart';
import '../curriculum/versioned_fidel_catalog.dart';

enum AudioPurpose { narration, effects, music }

enum AudioFormat { mp3 }

enum AudioReviewRole { rights, consent, nativeSpeaker, educator }

/// Recorded evidence is a review record, not authentication of the reviewer or
/// proof that the referenced document is sufficient. No approvals are bundled.
final class AudioReviewEvidence {
  AudioReviewEvidence(
      {required this.evidenceId,
      required this.role,
      required this.reviewerId,
      required this.evidenceReference,
      required this.contentVersion,
      required this.assetSha256,
      required DateTime reviewedAt})
      : reviewedAt = _utc(reviewedAt) {
    for (final text in [evidenceId, reviewerId, evidenceReference]) {
      _text(text);
    }
    _contentVersion(contentVersion);
    _hash(assetSha256);
  }
  final String evidenceId,
      reviewerId,
      evidenceReference,
      contentVersion,
      assetSha256;
  final AudioReviewRole role;
  final DateTime reviewedAt;
  Map<String, Object> toJson() => {
        'schemaVersion': '1',
        'evidenceId': evidenceId,
        'role': role.name,
        'reviewerId': reviewerId,
        'evidenceReference': evidenceReference,
        'contentVersion': contentVersion,
        'assetSha256': assetSha256,
        'reviewedAtMs': reviewedAt.millisecondsSinceEpoch,
      };
  factory AudioReviewEvidence.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'evidenceId',
      'role',
      'reviewerId',
      'evidenceReference',
      'contentVersion',
      'assetSha256',
      'reviewedAtMs'
    });
    return AudioReviewEvidence(
        evidenceId: _string(json['evidenceId']),
        role: _enum(AudioReviewRole.values, json['role']),
        reviewerId: _string(json['reviewerId']),
        evidenceReference: _string(json['evidenceReference']),
        contentVersion: _string(json['contentVersion']),
        assetSha256: _string(json['assetSha256']),
        reviewedAt: _time(json['reviewedAtMs']));
  }
}

/// This snapshot supports the existing glyph inventory only. Words, directions,
/// phrases, sentences and stories need their own approved ID/text catalogs
/// before a new target decoder can be introduced; none are invented here.
final class AudioManifestEntry {
  AudioManifestEntry(
      {required this.assetId,
      required this.glyphReference,
      required this.contentVersion,
      required this.bundledAssetPath,
      required this.sha256,
      required this.byteLength,
      required this.status,
      this.purpose = AudioPurpose.narration,
      this.format = AudioFormat.mp3,
      Iterable<CurriculumProvenance> provenance = const [],
      Iterable<AudioReviewEvidence> reviewEvidence = const []})
      : provenance = List.unmodifiable(provenance),
        reviewEvidence = List.unmodifiable(reviewEvidence) {
    _contentVersion(contentVersion);
    if (VersionedFidelCatalog.current.resolve(glyphReference)
            is! FidelGlyphDefinition ||
        assetId != idFor(glyphReference) ||
        purpose != AudioPurpose.narration) {
      throw const FormatException(
          'Unsupported audio target, identity or purpose');
    }
    validateLocalAudioPath(bundledAssetPath);
    _hash(sha256);
    _integer(byteLength, minimum: 1);
    final sources = <String>{};
    if (this.provenance.isEmpty) {
      throw const FormatException('Audio provenance is required');
    }
    for (final source in this.provenance) {
      for (final value in [
        source.sourceId,
        source.sourceReference,
        source.sourceRevision
      ]) {
        _text(value);
      }
      if (!sources.add(source.sourceId)) {
        throw const FormatException('Duplicate audio provenance');
      }
    }
    final ids = <String>{};
    for (final evidence in this.reviewEvidence) {
      if (!ids.add(evidence.evidenceId) ||
          evidence.contentVersion != contentVersion ||
          evidence.assetSha256 != sha256) {
        throw const FormatException(
            'Audio evidence must identify these exact bytes and version');
      }
    }
    if (status == CurriculumReviewStatus.approved &&
        !this
            .reviewEvidence
            .map((item) => item.role)
            .toSet()
            .containsAll(AudioReviewRole.values)) {
      throw const FormatException(
          'Approved audio requires rights, consent, native-speaker and educator evidence');
    }
  }

  final String assetId, contentVersion, bundledAssetPath, sha256;
  final CurriculumItemReference glyphReference;
  final int byteLength;
  final CurriculumReviewStatus status;
  final AudioPurpose purpose;
  final AudioFormat format;
  final List<CurriculumProvenance> provenance;
  final List<AudioReviewEvidence> reviewEvidence;

  static String idFor(CurriculumItemReference reference) =>
      'fidel.audio.glyph.${reference.itemId.split('.').last}.am';

  Map<String, Object> toJson() => {
        'schemaVersion': '1',
        'assetId': assetId,
        'targetKind': 'glyph',
        'glyphReference': glyphReference.toJson(),
        'language': 'am',
        'contentVersion': contentVersion,
        'bundledAssetPath': bundledAssetPath,
        'sha256': sha256,
        'byteLength': byteLength,
        'status': status.name,
        'purpose': purpose.name,
        'format': format.name,
        'provenance': [
          for (final source in provenance)
            {
              'schemaVersion': '1',
              'sourceId': source.sourceId,
              'sourceReference': source.sourceReference,
              'sourceRevision': source.sourceRevision,
            }
        ],
        'reviewEvidence': reviewEvidence.map((item) => item.toJson()).toList(),
      };
  factory AudioManifestEntry.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'assetId',
      'targetKind',
      'glyphReference',
      'language',
      'contentVersion',
      'bundledAssetPath',
      'sha256',
      'byteLength',
      'status',
      'purpose',
      'format',
      'provenance',
      'reviewEvidence'
    });
    if (json['targetKind'] != 'glyph' || json['language'] != 'am') {
      throw const FormatException('Unsupported audio content kind or language');
    }
    return AudioManifestEntry(
      assetId: _string(json['assetId']),
      glyphReference:
          CurriculumItemReference.fromJson(_object(json['glyphReference'])),
      contentVersion: _string(json['contentVersion']),
      bundledAssetPath: _string(json['bundledAssetPath']),
      sha256: _string(json['sha256']),
      byteLength: _integer(json['byteLength'], minimum: 1),
      status: _enum(CurriculumReviewStatus.values, json['status']),
      purpose: _enum(AudioPurpose.values, json['purpose']),
      format: _enum(AudioFormat.values, json['format']),
      provenance: _list(json['provenance']).map((value) {
        final row = _object(value);
        _keys(row,
            {'schemaVersion', 'sourceId', 'sourceReference', 'sourceRevision'});
        return CurriculumProvenance(
            sourceId: _string(row['sourceId']),
            sourceReference: _string(row['sourceReference']),
            sourceRevision: _string(row['sourceRevision']));
      }),
      reviewEvidence: _list(json['reviewEvidence'])
          .map((value) => AudioReviewEvidence.fromJson(_object(value))),
    );
  }
}

/// Facts generated/validated by build tooling against the actual Flutter bundle.
/// Runtime comparison is neither cryptographic byte verification nor proof of
/// human approval. No facts are currently shipped because no audio is bundled.
final class AudioBundledAsset {
  AudioBundledAsset(
      {required this.bundledAssetPath,
      required this.sha256,
      required this.byteLength,
      this.format = AudioFormat.mp3}) {
    validateLocalAudioPath(bundledAssetPath);
    _hash(sha256);
    _integer(byteLength, minimum: 1);
  }
  final String bundledAssetPath, sha256;
  final int byteLength;
  final AudioFormat format;
  Map<String, Object> toJson() => {
        'schemaVersion': '1',
        'bundledAssetPath': bundledAssetPath,
        'sha256': sha256,
        'byteLength': byteLength,
        'format': format.name
      };
  factory AudioBundledAsset.fromJson(Map<String, Object?> json) {
    _keys(json, {
      'schemaVersion',
      'bundledAssetPath',
      'sha256',
      'byteLength',
      'format'
    });
    return AudioBundledAsset(
        bundledAssetPath: _string(json['bundledAssetPath']),
        sha256: _string(json['sha256']),
        byteLength: _integer(json['byteLength'], minimum: 1),
        format: _enum(AudioFormat.values, json['format']));
  }
}

final class AudioBundleInventory {
  AudioBundleInventory(
      {required this.contentVersion,
      Iterable<AudioBundledAsset> assets = const []})
      : assets = _assetMap(assets) {
    _contentVersion(contentVersion);
  }
  static final current =
      AudioBundleInventory(contentVersion: AudioManifest.currentVersion);
  final String contentVersion;
  final Map<String, AudioBundledAsset> assets;
  Map<String, Object> toJson() => {
        'schemaVersion': '1',
        'contentVersion': contentVersion,
        'assets': assets.values.map((asset) => asset.toJson()).toList()
      };
  factory AudioBundleInventory.fromJson(Map<String, Object?> json) {
    _keys(json, {'schemaVersion', 'contentVersion', 'assets'});
    return AudioBundleInventory(
        contentVersion: _string(json['contentVersion']),
        assets: _list(json['assets'])
            .map((value) => AudioBundledAsset.fromJson(_object(value))));
  }
}

/// Only a validated manifest can construct a playable descriptor. A service
/// still needs to handle platform decode/playback errors honestly.
final class PlayableAudio {
  PlayableAudio._(AudioManifestEntry entry)
      : assetId = entry.assetId,
        bundledAssetPath = entry.bundledAssetPath,
        purpose = entry.purpose,
        sha256 = entry.sha256,
        contentVersion = entry.contentVersion,
        glyphReference = entry.glyphReference;
  final String assetId, bundledAssetPath, sha256, contentVersion;
  final AudioPurpose purpose;
  final CurriculumItemReference glyphReference;
}

final class AudioManifest {
  AudioManifest(
      {required this.contentVersion,
      Iterable<AudioManifestEntry> entries = const []})
      : entries = List.unmodifiable(entries) {
    _contentVersion(contentVersion);
    final ids = <String>{}, paths = <String>{};
    final references = <CurriculumItemReference>{};
    for (final entry in this.entries) {
      if (entry.contentVersion != contentVersion ||
          !ids.add(entry.assetId) ||
          !paths.add(entry.bundledAssetPath) ||
          !references.add(entry.glyphReference)) {
        throw const FormatException('Duplicate or cross-version audio entry');
      }
    }
  }
  static const currentVersion = 'fidel-audio-1';
  static final current = AudioManifest(contentVersion: currentVersion);
  final String contentVersion;
  final List<AudioManifestEntry> entries;

  PlayableAudio? resolveGlyph(CurriculumItemReference reference,
      {required AudioBundleInventory bundle}) {
    if (VersionedFidelCatalog.current.resolve(reference)
            is! FidelGlyphDefinition ||
        bundle.contentVersion != contentVersion) {
      return null;
    }
    final entry =
        entries.where((entry) => entry.glyphReference == reference).firstOrNull;
    if (entry == null || entry.status != CurriculumReviewStatus.approved) {
      return null;
    }
    final asset = bundle.assets[entry.bundledAssetPath];
    if (asset == null ||
        asset.sha256 != entry.sha256 ||
        asset.byteLength != entry.byteLength ||
        asset.format != entry.format) {
      return null;
    }
    return PlayableAudio._(entry);
  }

  Map<String, Object> toJson() => {
        'schemaVersion': '1',
        'contentVersion': contentVersion,
        'entries': entries.map((entry) => entry.toJson()).toList()
      };
  factory AudioManifest.fromJson(Map<String, Object?> json) {
    _keys(json, {'schemaVersion', 'contentVersion', 'entries'});
    return AudioManifest(
        contentVersion: _string(json['contentVersion']),
        entries: _list(json['entries'])
            .map((value) => AudioManifestEntry.fromJson(_object(value))));
  }
}

void validateLocalAudioPath(String path) {
  if (path != path.trim() ||
      !RegExp(r'^assets/audio/(?:[a-z0-9]+(?:[_-][a-z0-9]+)*/)*[a-z0-9]+(?:[_-][a-z0-9]+)*\.mp3$')
          .hasMatch(path)) {
    throw const FormatException(
        'Audio must use a canonical local MP3 asset path');
  }
}

Map<String, AudioBundledAsset> _assetMap(Iterable<AudioBundledAsset> assets) {
  final result = <String, AudioBundledAsset>{};
  for (final asset in assets) {
    if (result.containsKey(asset.bundledAssetPath)) {
      throw const FormatException('Duplicate bundled audio path');
    }
    result[asset.bundledAssetPath] = asset;
  }
  return Map.unmodifiable(result);
}

void _contentVersion(String version) {
  if (version != AudioManifest.currentVersion) {
    throw const FormatException('Unsupported audio content version');
  }
}

void _hash(String hash) {
  if (hash.length != 64 || !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
    throw const FormatException('Invalid audio SHA256');
  }
}

void _text(String value) {
  if (value.isEmpty || value != value.trim() || value.length > 2048) {
    throw const FormatException('Invalid audio review text');
  }
}

DateTime _utc(DateTime value) {
  if (!value.isUtc) {
    throw const FormatException('Audio review dates must be UTC');
  }
  return DateTime.fromMillisecondsSinceEpoch(value.millisecondsSinceEpoch,
      isUtc: true);
}

DateTime _time(Object? value) => DateTime.fromMillisecondsSinceEpoch(
    _integer(value, minimum: -8640000000000000, maximum: 8640000000000000),
    isUtc: true);
int _integer(Object? value, {int minimum = 0, int maximum = 9007199254740991}) {
  if (value is! num ||
      !value.isFinite ||
      value < minimum ||
      value > maximum ||
      value.truncateToDouble() != value) {
    throw const FormatException('Invalid integral audio number');
  }
  return value.toInt();
}

void _keys(Map<String, Object?> json, Set<String> keys) {
  if (json['schemaVersion'] is! String ||
      json['schemaVersion'] != '1' ||
      json.length != keys.length ||
      !json.keys.every(keys.contains)) {
    throw const FormatException('Unsupported audio record');
  }
}

Map<String, Object?> _object(Object? value) {
  if (value is! Map || !value.keys.every((key) => key is String)) {
    throw const FormatException('Invalid audio object');
  }
  return Map<String, Object?>.from(value);
}

List<Object?> _list(Object? value) => value is List
    ? List<Object?>.from(value)
    : (throw const FormatException('Invalid audio collection'));
String _string(Object? value) => value is String
    ? value
    : (throw const FormatException('Invalid audio string'));
T _enum<T extends Enum>(List<T> values, Object? value) =>
    values.where((entry) => entry.name == value).firstOrNull ??
    (throw const FormatException('Unknown audio value'));
