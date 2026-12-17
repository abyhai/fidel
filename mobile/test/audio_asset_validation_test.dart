import 'package:crypto/crypto.dart';
import 'package:fidel_kids/core/audio/audio_manifest.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Flutter 3.27 browser tests cannot resolve relative imports outside test/.
// This is the same dev-only implementation exported by tool/validate_audio_assets.dart.
import 'support/audio_asset_validation.dart';
import 'support/audio_manifest_fixture.dart';

/// Header-shaped synthetic bytes, not decoded sound or a pronunciation asset.
Uint8List _frames() {
  final bytes = Uint8List(834);
  bytes.setRange(0, 4, [0xff, 0xfb, 0x90, 0]);
  bytes.setRange(417, 421, [0xff, 0xfb, 0x90, 0]);
  return bytes;
}

ByteData _inventory(Iterable<String> paths) =>
    const StandardMessageCodec().encodeMessage({
      for (final path in paths)
        path: [
          {'asset': path}
        ]
    })!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const path = 'assets/audio/fidel/1200.mp3';

  Future<AudioBundleInventory> validate(
    Uint8List bytes, {
    String? hash,
    int? byteLength,
    Iterable<String> paths = const [path],
  }) {
    final entry = fixtureAudioEntry(
        hash: hash ?? sha256.convert(bytes).toString(),
        byteLength: byteLength ?? bytes.length);
    return validateAudioAssets(
      manifest: AudioManifest(
          contentVersion: AudioManifest.currentVersion, entries: [entry]),
      flutterAssetManifest: _inventory(paths),
      readAsset: (_) async => bytes,
    );
  }

  test('tool compares actual bytes/hash/length and exact generated inventory',
      () async {
    final bytes = _frames();
    final inventory = await validate(bytes);
    expect(inventory.assets.keys, [path]);
    expect(inventory.assets[path]!.sha256, sha256.convert(bytes).toString());
    expect(inventory.assets[path]!.byteLength, 834);
  });

  test(
      'changed bytes, truncated files and incorrect reviewed lengths fail closed',
      () async {
    final original = _frames();
    final hash = sha256.convert(original).toString();
    final changed = Uint8List.fromList(original)..[100] = 1;
    await expectLater(validate(changed, hash: hash), throwsFormatException);
    await expectLater(validate(original, byteLength: original.length + 1),
        throwsFormatException);
    await expectLater(validate(Uint8List.fromList(original.take(700).toList())),
        throwsFormatException);
  });

  test(
      'approved missing/unbundled assets and undeclared audio reject before playback',
      () async {
    await expectLater(validate(_frames(), paths: []), throwsFormatException);
    await expectLater(
        validate(_frames(), paths: [path, 'assets/audio/fidel/unreviewed.mp3']),
        throwsFormatException);
    await expectLater(
        validateAudioAssets(
            manifest: AudioManifest.current,
            flutterAssetManifest: _inventory([path]),
            readAsset: (_) async => _frames()),
        throwsFormatException);
    final entry = fixtureAudioEntry(hash: sha256.convert(_frames()).toString());
    await expectLater(
        validateAudioAssets(
            manifest: AudioManifest(
                contentVersion: AudioManifest.currentVersion, entries: [entry]),
            flutterAssetManifest: _inventory([path]),
            readAsset: (_) async =>
                throw StateError('Missing actual bundle bytes')),
        throwsStateError);
  });

  test(
      'actual inventory rejects aliases, variants, traversal and malformed maps',
      () {
    for (final invalid in <Object?>[
      'not a Flutter map',
      [path],
      {1: []},
      {path: 'not variants'},
      {path: []},
      {
        path: [
          {'asset': 'https://example.com/audio.mp3'}
        ]
      },
      {
        path: [
          {'asset': path, 'dpr': 2}
        ]
      },
      {
        path: [
          {'asset': path},
          {'asset': path}
        ]
      },
      {
        'assets/audio/../1200.mp3': [
          {'asset': path}
        ]
      },
      {
        'assets/audio/%2e%2e/1200.mp3': [
          {'asset': path}
        ]
      },
      for (final misplaced in [
        'assets/mascots/unreviewed.mp3',
        'assets/mascots/unreviewed.MP3',
        'assets/audio/fidel/1200.MP3',
        for (final extension in [
          'WAV',
          'M4A',
          'OGG',
          'AAC',
          'FLAC',
          'OPUS'
        ]) ...[
          'assets/mascots/unreviewed.$extension',
          'assets/audio/fidel/1200.$extension'
        ],
      ])
        {
          misplaced: [
            {'asset': misplaced}
          ],
        },
      {
        'assets/mascots/buna.png': [
          {'asset': 'assets/mascots/unreviewed.mp3'},
        ],
      },
    ]) {
      final data = const StandardMessageCodec().encodeMessage(invalid)!;
      expect(() => audioBundlePaths(data), throwsFormatException);
    }
    final nonAudio = const StandardMessageCodec().encodeMessage({
      'assets/mascots/buna.png': [
        {'asset': 'assets/mascots/buna.png', 'dpr': 1},
        {'asset': 'assets/mascots/2.0x/buna.png', 'dpr': 2},
      ],
      'assets/fonts/Nunito.ttf': [
        {'asset': 'assets/fonts/Nunito.ttf'}
      ],
    })!;
    expect(audioBundlePaths(nonAudio), isEmpty);
  });

  test(
      'header-shaped MPEG1/2/2.5 and variable bitrate frames are plausible only',
      () {
    expect(hasPlausibleMp3Frames(_frames()), isTrue);
    final mpeg2 = Uint8List(416)
      ..setRange(0, 4, [0xff, 0xf3, 0x80, 0])
      ..setRange(208, 212, [0xff, 0xf3, 0x80, 0]);
    final mpeg25 = Uint8List(834)
      ..setRange(0, 4, [0xff, 0xe3, 0x80, 0])
      ..setRange(417, 421, [0xff, 0xe3, 0x80, 0]);
    final variable = Uint8List(939)
      ..setRange(0, 4, [0xff, 0xfb, 0x90, 0])
      ..setRange(417, 421, [0xff, 0xfb, 0xa0, 0]);
    expect(hasPlausibleMp3Frames(mpeg2), isTrue);
    expect(hasPlausibleMp3Frames(mpeg25), isTrue);
    expect(hasPlausibleMp3Frames(variable), isTrue);
  });

  test(
      'ID3v2 tag sizes, reserved flags, footer and following frames are checked',
      () {
    final withTag = Uint8List.fromList(
        [0x49, 0x44, 0x33, 3, 0, 0, 0, 0, 0, 0, ..._frames()]);
    expect(hasPlausibleMp3Frames(withTag), isTrue);
    final footer = Uint8List.fromList([
      0x49,
      0x44,
      0x33,
      4,
      0,
      0x10,
      0,
      0,
      0,
      0,
      0x33,
      0x44,
      0x49,
      4,
      0,
      0x10,
      0,
      0,
      0,
      0,
      ..._frames(),
    ]);
    expect(hasPlausibleMp3Frames(footer), isTrue);
    for (final broken in [
      Uint8List.fromList(withTag)..[3] = 5,
      Uint8List.fromList(withTag)..[5] = 1,
      Uint8List.fromList(withTag)..[6] = 128,
      Uint8List.fromList(withTag)..[8] = 127,
      Uint8List.fromList(footer)..[10] = 0,
      Uint8List.fromList(footer)..[13] = 3,
      Uint8List.fromList(withTag.take(10).toList()),
    ]) {
      expect(hasPlausibleMp3Frames(broken), isFalse);
    }
  });

  test('extension/hash alone cannot pass malformed or unsupported MP3 headers',
      () async {
    for (final broken in [
      Uint8List(834),
      Uint8List.fromList(_frames())..[0] = 0,
      Uint8List.fromList(_frames())..[1] = 0xfd, // Layer II, not MP3.
      Uint8List.fromList(_frames())..[1] = 0xeb, // Reserved version.
      Uint8List.fromList(_frames())..[2] = 0, // Free bitrate unsupported.
      Uint8List.fromList(_frames())..[2] = 0xf0, // Invalid bitrate.
      Uint8List.fromList(_frames())..[2] = 0x9c, // Reserved sample rate.
      Uint8List.fromList(_frames())..[3] = 2, // Reserved emphasis.
      Uint8List.fromList(_frames())..[417] = 0,
      Uint8List.fromList(_frames())..[419] = 0x94, // Inconsistent sample rate.
    ]) {
      await expectLater(validate(broken), throwsFormatException);
    }
  });
}
