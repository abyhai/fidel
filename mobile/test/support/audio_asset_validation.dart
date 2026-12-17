import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fidel_kids/core/audio/audio_manifest.dart';
import 'package:fidel_kids/core/curriculum/curriculum_metadata.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

final _audioSuffix =
    RegExp(r'\.(?:mp3|wav|m4a|ogg|aac|flac|opus)$', caseSensitive: false);

bool _audioCandidate(String path) =>
    path.startsWith('assets/audio/') || _audioSuffix.hasMatch(path);

/// Build/test tooling only. Production must not import the crypto dev dependency.
/// This reads Flutter's actual generated binary inventory, not pubspec guesses.
Set<String> audioBundlePaths(ByteData encodedManifest) {
  final decoded = const StandardMessageCodec().decodeMessage(encodedManifest);
  if (decoded is! Map || !decoded.keys.every((key) => key is String)) {
    throw const FormatException(
        'Unsupported generated Flutter asset inventory');
  }
  final paths = <String>{};
  for (final entry in decoded.entries) {
    final path = entry.key as String;
    final variants = entry.value;
    // Recognizable audio cannot bypass approval by being placed in another
    // declared directory or disguised as an image/font variant. This is a
    // filename/content-inventory gate, not MIME sniffing or media decoding.
    final audioVariant = variants is List &&
        variants.any((variant) =>
            variant is Map &&
            variant['asset'] is String &&
            _audioCandidate(variant['asset'] as String));
    if (!_audioCandidate(path) && !audioVariant) continue;
    validateLocalAudioPath(path);
    if (variants is! List ||
        variants.length != 1 ||
        variants.single is! Map ||
        (variants.single as Map)['asset'] != path ||
        (variants.single as Map).keys.any((key) => key != 'asset')) {
      throw const FormatException(
          'Audio needs one exact bundled asset, without variants or aliases');
    }
    paths.add(path);
  }
  return Set.unmodifiable(paths);
}

/// Compares real local bundle bytes to exact-byte review records. Header checks
/// are structural plausibility checks, not MP3 decoding, audibility, linguistic
/// accuracy, ownership verification or proof that a human review took place.
Future<AudioBundleInventory> validateAudioAssets({
  required AudioManifest manifest,
  required ByteData flutterAssetManifest,
  required Future<Uint8List> Function(String path) readAsset,
}) async {
  final paths = audioBundlePaths(flutterAssetManifest);
  final approved = {
    for (final entry in manifest.entries)
      if (entry.status == CurriculumReviewStatus.approved)
        entry.bundledAssetPath: entry
  };
  if (paths.length != approved.length || !paths.containsAll(approved.keys)) {
    throw const FormatException(
        'Approved audio and generated bundle inventory differ');
  }
  final assets = <AudioBundledAsset>[];
  for (final entry in approved.values) {
    final bytes = await readAsset(entry.bundledAssetPath);
    if (bytes.length != entry.byteLength ||
        sha256.convert(bytes).toString() != entry.sha256) {
      throw FormatException(
          'Audio bytes differ from reviewed content: ${entry.assetId}');
    }
    if (!hasPlausibleMp3Frames(bytes)) {
      throw FormatException(
          'Unsupported or malformed MP3 headers: ${entry.assetId}');
    }
    assets.add(AudioBundledAsset(
        bundledAssetPath: entry.bundledAssetPath,
        sha256: entry.sha256,
        byteLength: entry.byteLength,
        format: entry.format));
  }
  return AudioBundleInventory(
      contentVersion: manifest.contentVersion, assets: assets);
}

Future<AudioBundleInventory> validateCurrentAudioBundle(
    {AssetBundle? bundle}) async {
  final assets = bundle ?? rootBundle;
  // Match the pinned Flutter AssetManifest loader: web builds wrap the same
  // StandardMessageCodec bytes in JSON/base64 for browser delivery.
  final ByteData encoded;
  if (kIsWeb) {
    final wrapped =
        jsonDecode(await assets.loadString('AssetManifest.bin.json'));
    if (wrapped is! String) {
      throw const FormatException('Invalid generated web asset inventory');
    }
    encoded = ByteData.sublistView(base64Decode(wrapped));
  } else {
    encoded = await assets.load('AssetManifest.bin');
  }
  return validateAudioAssets(
      manifest: AudioManifest.current,
      flutterAssetManifest: encoded,
      readAsset: (path) async {
        final data = await assets.load(path);
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      });
}

/// Requires two complete, consecutive Layer III frames following an optional
/// ID3v2.2/2.3/2.4 tag. Free bitrate and unknown tag versions fail closed.
/// References: https://samples.ffmpeg.org/A-codecs/sf/mpeg_header.html and
/// https://github.com/id3/ID3v2.4/blob/master/id3v2.40-structure.txt .
/// Frame payloads are not decoded; real-media/device tests remain necessary.
bool hasPlausibleMp3Frames(Uint8List bytes) {
  var offset = 0;
  if (bytes.length >= 3 &&
      bytes[0] == 0x49 &&
      bytes[1] == 0x44 &&
      bytes[2] == 0x33) {
    if (bytes.length < 10 || bytes[3] < 2 || bytes[3] > 4 || bytes[4] == 0xff) {
      return false;
    }
    final version = bytes[3];
    final reservedFlags = switch (version) { 2 => 0x3f, 3 => 0x1f, _ => 0x0f };
    if ((bytes[5] & reservedFlags) != 0 ||
        bytes.skip(6).take(4).any((value) => value >= 128)) {
      return false;
    }
    final size =
        (bytes[6] << 21) | (bytes[7] << 14) | (bytes[8] << 7) | bytes[9];
    offset = 10 + size;
    if (version == 4 && (bytes[5] & 0x10) != 0) {
      if (offset + 10 > bytes.length ||
          bytes[offset] != 0x33 ||
          bytes[offset + 1] != 0x44 ||
          bytes[offset + 2] != 0x49) {
        return false;
      }
      for (var index = 3; index < 10; index++) {
        if (bytes[offset + index] != bytes[index]) return false;
      }
      offset += 10;
    }
  }
  final first = _frame(bytes, offset);
  if (first == null) return false;
  final second = _frame(bytes, offset + first.length);
  return second != null &&
      first.version == second.version &&
      first.sampleRate == second.sampleRate;
}

({int length, int version, int sampleRate})? _frame(
    Uint8List bytes, int offset) {
  if (offset < 0 ||
      offset + 4 > bytes.length ||
      bytes[offset] != 0xff ||
      (bytes[offset + 1] & 0xe0) != 0xe0) {
    return null;
  }
  final version = (bytes[offset + 1] >> 3) & 3;
  final layer = (bytes[offset + 1] >> 1) & 3;
  final bitrate = (bytes[offset + 2] >> 4) & 15;
  final sample = (bytes[offset + 2] >> 2) & 3;
  if (version == 1 ||
      layer != 1 ||
      bitrate == 0 ||
      bitrate == 15 ||
      sample == 3 ||
      (bytes[offset + 3] & 3) == 2) {
    return null;
  }
  const mpeg1 = [
    0,
    32,
    40,
    48,
    56,
    64,
    80,
    96,
    112,
    128,
    160,
    192,
    224,
    256,
    320
  ];
  const mpeg2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];
  final frequency = [44100, 48000, 32000][sample] ~/
      (version == 3 ? 1 : (version == 2 ? 2 : 4));
  final bits = (version == 3 ? mpeg1 : mpeg2)[bitrate] * 1000;
  final length = (version == 3 ? 144 : 72) * bits ~/ frequency +
      ((bytes[offset + 2] >> 1) & 1);
  if (length < 6 || offset + length > bytes.length) return null;
  return (length: length, version: version, sampleRate: frequency);
}
