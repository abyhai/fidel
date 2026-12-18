import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import '../curriculum/versioned_fidel_catalog.dart';
import '../profiles/child_profile.dart';
import 'content_json.dart';
import 'content_review.dart';

enum ContentKind {
  reference,
  rule,
  exception,
  vocabulary,
  image,
  audio,
  reading,
  question,
  gameConfig,
  translation,
  prerequisite,
  lesson
}

final class ContentEntry {
  ContentEntry._(this.id, this.kind, this.version, this.data, this.references,
      this.sources, this.review);
  final String id;
  final ContentKind kind;
  final int version;
  final Map<String, Object?> data;
  final List<String> references;
  final List<ContentSource> sources;
  final ContentReview review;
  factory ContentEntry.fromJson(Object? value, {required String packageId}) {
    final map = contentObject(value, {
      'id',
      'kind',
      'version',
      'data',
      'references',
      'provenance',
      'review'
    });
    final id = contentIdentifier(map['id']);
    final kind =
        ContentKind.values.where((v) => v.name == map['kind']).firstOrNull;
    if (kind == null) {
      throw const FormatException('Unknown content record kind');
    }
    if (kind != ContentKind.reference &&
        !id.startsWith('content.$packageId.')) {
      throw const FormatException('Content ID outside package namespace');
    }
    final version = contentInteger(map['version'], minimum: 1);
    final data = contentObject(immutableContentJson(map['data']));
    final refs = contentIds(map['references']);
    final sources = ContentSource.list(map['provenance']);
    final provisional = ContentEntry._(id, kind, version,
        Map.unmodifiable(data), refs, sources, const ContentReview.draft());
    provisional._validate(packageId);
    final review = ContentReview.fromJson(map['review'],
        expectedHash: provisional.contentHash);
    return ContentEntry._(
        id, kind, version, Map.unmodifiable(data), refs, sources, review);
  }
  Map<String, Object?> get body => {
        'id': id,
        'kind': kind.name,
        'version': version,
        'data': data,
        'references': references,
        'provenance': sources.map((s) => s.toJson()).toList()
      };
  String get contentHash => contentSha256(body);
  Map<String, Object?> toJson() => {...body, 'review': review.toJson()};
  String title(bool amharic) {
    final text = contentObject(data['title']);
    return text[amharic ? 'am' : 'en'] as String;
  }

  List<String> get lessonItems =>
      contentIds(data['items'], minimum: 1, maximum: 231);

  void _validate(String packageId) {
    void fields(Set<String> keys) => contentObject(data, keys);
    void bilingual(Object? value) {
      final text = contentObject(value, {'en', 'am'});
      contentText(text['en']);
      contentText(text['am']);
    }

    void refsExist(Iterable<String> values) {
      if (values.any((v) => !references.contains(v))) {
        throw const FormatException('Undeclared content dependency');
      }
    }

    void baseItems(Object? value, {bool glyphs = false, bool unique = true}) {
      for (final id
          in contentIds(value, minimum: 1, maximum: 231, unique: unique)) {
        final item = VersionedFidelCatalog.current.items
            .where((i) => i.reference.itemId == id)
            .firstOrNull;
        if (item == null || (glyphs && item is! FidelGlyphDefinition)) {
          throw const FormatException('Unknown installed curriculum reference');
        }
      }
    }

    switch (kind) {
      case ContentKind.reference:
        fields({'itemId', 'value'});
        final item = VersionedFidelCatalog.current.items
            .where((i) => i.reference.itemId == data['itemId'])
            .firstOrNull;
        final expected = switch (item) {
          FidelGlyphDefinition(:final glyph) => glyph,
          FidelFamilyDefinition(:final rootCodePoint) =>
            String.fromCharCode(rootCodePoint),
          FidelOrderDefinition(:final ordinal) => '$ordinal',
          _ => null
        };
        if (item == null ||
            id != data['itemId'] ||
            data['value'] != expected ||
            references.isNotEmpty) {
          throw const FormatException(
              'Reference must preserve installed curriculum identity');
        }
      case ContentKind.rule:
        fields({'text', 'ruleType', 'items'});
        bilingual(data['text']);
        if (!{'structural', 'pronunciation', 'order'}
            .contains(data['ruleType'])) {
          throw const FormatException('Unknown rule type');
        }
        baseItems(data['items'], glyphs: true);
        refsExist(contentIds(data['items']));
      case ContentKind.exception:
        fields({'text', 'ruleId', 'items'});
        bilingual(data['text']);
        refsExist([contentIdentifier(data['ruleId'])]);
        baseItems(data['items'], glyphs: true);
        refsExist(contentIds(data['items']));
      case ContentKind.vocabulary:
        fields({'text', 'meaning', 'items', 'illustrationId'});
        bilingual(data['meaning']);
        final text = contentText(data['text'], maximum: 64);
        baseItems(data['items'], glyphs: true, unique: false);
        final glyphs = contentIds(data['items'], unique: false)
            .map((id) => VersionedFidelCatalog.current.glyphs
                .singleWhere((g) => g.reference.itemId == id)
                .glyph)
            .join();
        if (text != glyphs) {
          throw const FormatException(
              'Vocabulary must match its ordered glyph references');
        }
        refsExist(contentIds(data['items'], unique: false));
        if (data['illustrationId'] != null) {
          refsExist([contentIdentifier(data['illustrationId'])]);
        }
      case ContentKind.image:
        fields({
          'mime',
          'bytes',
          'sha256',
          'dataBase64',
          'license',
          'alt',
          'width',
          'height'
        });
        bilingual(data['alt']);
        _asset(image: true);
        contentInteger(data['width'], minimum: 1, maximum: 4096);
        contentInteger(data['height'], minimum: 1, maximum: 4096);
      case ContentKind.audio:
        fields({
          'mime',
          'bytes',
          'sha256',
          'dataBase64',
          'license',
          'durationMs',
          'transcript',
          'items'
        });
        _asset(image: false);
        contentInteger(data['durationMs'], minimum: 100, maximum: 120000);
        contentText(data['transcript']);
        baseItems(data['items'], glyphs: true);
        refsExist(contentIds(data['items']));
      case ContentKind.reading:
        fields({'title', 'pages'});
        bilingual(data['title']);
        for (final raw in contentList(data['pages'], minimum: 1, maximum: 32)) {
          final page =
              contentObject(raw, {'text', 'illustrationId', 'audioId'});
          contentText(page['text']);
          for (final key in ['illustrationId', 'audioId']) {
            if (page[key] != null) refsExist([contentIdentifier(page[key])]);
          }
        }
      case ContentKind.question:
        fields({'prompt', 'choices', 'correctId', 'readingId', 'skill'});
        bilingual(data['prompt']);
        final ids = <String>{};
        for (final raw
            in contentList(data['choices'], minimum: 2, maximum: 4)) {
          final choice = contentObject(raw, {'id', 'label'});
          if (!ids.add(contentIdentifier(choice['id']))) {
            throw const FormatException('Duplicate question choice');
          }
          bilingual(choice['label']);
        }
        if (!ids.contains(data['correctId']) ||
            !{'readingComprehension', 'sequencing'}.contains(data['skill'])) {
          throw const FormatException('Invalid question answer or skill');
        }
        refsExist([contentIdentifier(data['readingId'])]);
      case ContentKind.gameConfig:
        fields({'task', 'choices', 'length', 'items'});
        if (!{'visualMatching', 'familyOrderSequencing', 'wordTileSequencing'}
            .contains(data['task'])) {
          throw const FormatException('Unsupported game task');
        }
        contentInteger(data['choices'], minimum: 2, maximum: 4);
        contentInteger(data['length'], minimum: 1, maximum: 7);
        baseItems(data['items'], glyphs: true);
        refsExist(contentIds(data['items']));
      case ContentKind.translation:
        fields({'key', 'text'});
        bilingual(data['text']);
        if (!contentIdentifier(data['key']).startsWith('content.$packageId.')) {
          throw const FormatException(
              'Content cannot override application UI translations');
        }
      case ContentKind.prerequisite:
        fields({'before', 'after', 'skill'});
        baseItems([data['before'], data['after']], glyphs: true);
        if (data['before'] == data['after'] ||
            !{'visualMatching', 'familyOrderSequencing', 'wordTileSequencing'}
                .contains(data['skill'])) {
          throw const FormatException('Invalid prerequisite');
        }
        refsExist([
          contentIdentifier(data['before']),
          contentIdentifier(data['after'])
        ]);
      case ContentKind.lesson:
        fields({'title', 'items', 'gameConfigId', 'prerequisites', 'ageBands'});
        bilingual(data['title']);
        baseItems(data['items'], glyphs: true);
        refsExist(contentIds(data['items']));
        if (data['gameConfigId'] != null) {
          refsExist([contentIdentifier(data['gameConfigId'])]);
        }
        refsExist(contentIds(data['prerequisites']));
        final ages = contentList(data['ageBands'], minimum: 1, maximum: 3);
        if (ages.toSet().length != ages.length ||
            ages.any((v) => !AgeBand.values.any((a) => a.name == v))) {
          throw const FormatException('Invalid lesson age bands');
        }
    }
  }

  void _asset({required bool image}) {
    final mime = contentText(data['mime'], maximum: 32);
    if (!(image ? {'image/png', 'image/jpeg'} : {'audio/mpeg', 'audio/wav'})
        .contains(mime)) {
      throw const FormatException('Executable or unsupported asset type');
    }
    final length =
        contentInteger(data['bytes'], minimum: 8, maximum: 1024 * 1024);
    final encoded = contentText(data['dataBase64'], maximum: 1400000);
    final Uint8List bytes;
    try {
      bytes = base64Decode(encoded);
    } catch (_) {
      throw const FormatException('Invalid embedded asset');
    }
    if (bytes.length != length ||
        base64Encode(bytes) != encoded ||
        sha256.convert(bytes).toString() != data['sha256']) {
      throw const FormatException('Asset length, encoding or checksum differs');
    }
    final valid = switch (mime) {
      'image/png' => bytes.length >= 24 &&
          base64Encode(bytes.sublist(0, 8)) == 'iVBORw0KGgo=',
      'image/jpeg' => bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255,
      'audio/mpeg' =>
        ascii.decode(bytes.sublist(0, 3), allowInvalid: true) == 'ID3' ||
            (bytes[0] == 255 && (bytes[1] & 224) == 224),
      'audio/wav' => bytes.length >= 12 &&
          ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
          ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WAVE',
      _ => false,
    };
    if (!valid) {
      throw const FormatException('Asset signature differs from its type');
    }
    final license = contentObject(data['license'], {'id', 'reference'});
    contentText(license['id'], maximum: 160);
    contentText(license['reference'], maximum: 1000);
    if (mime == 'image/png') {
      final view = ByteData.sublistView(bytes);
      if (view.getUint32(16) != data['width'] ||
          view.getUint32(20) != data['height']) {
        throw const FormatException('PNG dimensions differ');
      }
    }
  }
}

List<String> contentIds(Object? value,
    {int minimum = 0, int maximum = 512, bool unique = true}) {
  final ids = contentList(value, minimum: minimum, maximum: maximum)
      .map(contentIdentifier)
      .toList();
  if (unique && ids.toSet().length != ids.length) {
    throw const FormatException('Duplicate content reference');
  }
  return List.unmodifiable(ids);
}
