import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/content/content_editor.dart';
import 'package:fidel_kids/core/content/content_entry.dart';
import 'package:fidel_kids/core/content/content_json.dart';
import 'package:fidel_kids/core/content/content_package.dart';
import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';

const source = [
  {'id': 'test-fixture', 'reference': 'Synthetic test only', 'revision': '1'}
];
Map<String, Object?> draft() => contentObject(jsonDecode(ContentEditor.run(
        'draft', null, draftId: 'test-pack', options: {
      'source-id': 'test-fixture',
      'source': 'Synthetic test only',
      'revision': '1'
    }).text));
Map<String, Object?> entry(String id, String kind, Map<String, Object?> data,
        {List<String> references = const []}) =>
    {
      'id': id,
      'kind': kind,
      'version': 1,
      'data': data,
      'references': references,
      'provenance': source,
      'review': {'status': 'draft'},
    };
Map<String, String> reviewOptions(String hash, {String? id}) => {
      'reviewer': 'synthetic-test-reviewer',
      'reference': 'NOT an educational approval',
      'at': '2026-12-18T12:00:00Z',
      'hash': hash,
      if (id != null) 'entry': id,
    };
ContentPackage withEntries(List<Map<String, Object?>> entries) =>
    ContentPackage.fromJson({...draft(), 'entries': entries});

void main() {
  final base = VersionedFidelCatalog.current;
  final glyph = base.glyphs.first;
  Map<String, Object?> lesson({List<String> prerequisites = const []}) =>
      entry('content.test-pack.first', 'lesson', {
        'title': {'en': 'Test only', 'am': 'ሀ'},
        'items': [glyph.reference.itemId],
        'gameConfigId': null,
        'prerequisites': prerequisites,
        'ageBands': ['preschool'],
      }, references: [
        glyph.reference.itemId,
        ...prerequisites
      ]);

  test('bounded canonical JSON rejects duplicate escaped keys and nesting', () {
    expect(() => decodeContentJson(r'{"id":1,"\u0069d":2}'),
        throwsFormatException);
    expect(() => decodeContentJson('${'[' * 25}0${']' * 25}'),
        throwsFormatException);
    expect(
        () => decodeContentJson('"ሀ"', maximumBytes: 4), throwsFormatException);
    expect(canonicalContentJson({'b': 1.0, 'a': 2}), '{"a":2,"b":1}');
    expect(contentSha256({'b': 1.0, 'a': 2}), contentSha256({'a': 2, 'b': 1}));
  });
  test('draft round trips without changing base identity or approving content',
      () {
    final pack = ContentPackage.fromJson(draft());
    expect(ContentPackage.decode(pack.encode()).contentHash, pack.contentHash);
    expect(pack.toCatalog().glyphs.map((g) => g.glyph),
        base.glyphs.map((g) => g.glyph));
    expect(pack.approvedLessons, isEmpty);
    expect(pack.requireApprovedActivation, throwsFormatException);
  });
  test('unknown schema fields and curriculum changes fail closed', () {
    for (final map in [
      {...draft(), 'extra': true},
      {...draft(), 'schemaVersion': 2},
      {...draft(), 'baseVersion': 'replacement'},
      {...draft(), 'packageId': '../escape'}
    ]) {
      expect(() => ContentPackage.fromJson(map), throwsFormatException);
    }
  });
  test('reference overlay cannot reinterpret saved progress', () {
    final ref = entry(glyph.reference.itemId, 'reference',
        {'itemId': glyph.reference.itemId, 'value': glyph.glyph});
    expect(withEntries([ref]).toCatalog().glyphs.first.glyph, glyph.glyph);
    ref['data'] = {'itemId': glyph.reference.itemId, 'value': 'different'};
    expect(() => withEntries([ref]), throwsFormatException);
  });
  test('entry IDs, duplicate IDs, declared dependencies and kinds validated',
      () {
    final reading = entry('content.test-pack.reader', 'reading', {
      'title': {'en': 'Test', 'am': 'ሀ'},
      'pages': [
        {
          'text': 'ሀ',
          'illustrationId': 'content.test-pack.missing',
          'audioId': null
        }
      ]
    });
    expect(() => withEntries([reading]), throwsFormatException);
    final translated = entry('content.test-pack.label', 'translation', {
      'key': 'content.test-pack.label',
      'text': {'en': 'Test', 'am': 'ሀ'}
    });
    expect(() => withEntries([translated, translated]), throwsFormatException);
    translated['data'] = {
      'key': 'purchase.price',
      'text': {'en': 'Test', 'am': 'ሀ'}
    };
    expect(() => withEntries([translated]), throwsFormatException);
  });
  test('future engine/app package can be inspected but never activated', () {
    final future =
        ContentPackage.fromJson({...draft(), 'minimumAppVersion': '1.0.0'});
    expect(future.requireCompatible, throwsFormatException);
    expect(
        ContentPackage.fromJson(
            {...draft(), 'engineVersion': 'fidel-content.2'}).requireCompatible,
        throwsFormatException);
  });
  test('all authored text/config types validate without granting review', () {
    final id = glyph.reference.itemId;
    final records = [
      entry('content.test-pack.rule', 'rule', {
        'text': {'en': 'Synthetic', 'am': 'ሀ'},
        'ruleType': 'structural',
        'items': [id]
      }, references: [
        id
      ]),
      entry('content.test-pack.exception', 'exception', {
        'text': {'en': 'Synthetic', 'am': 'ሀ'},
        'ruleId': 'content.test-pack.rule',
        'items': [id]
      }, references: [
        id,
        'content.test-pack.rule'
      ]),
      entry('content.test-pack.word', 'vocabulary', {
        'text': glyph.glyph * 2,
        'meaning': {'en': 'Synthetic', 'am': 'ሀ'},
        'items': [id, id],
        'illustrationId': null
      }, references: [
        id
      ]),
      entry('content.test-pack.story', 'reading', {
        'title': {'en': 'Synthetic', 'am': 'ሀ'},
        'pages': [
          {'text': 'ሀ', 'illustrationId': null, 'audioId': null}
        ]
      }),
      entry('content.test-pack.question', 'question', {
        'prompt': {'en': 'Synthetic', 'am': 'ሀ'},
        'choices': [
          for (final choice in ['a', 'b'])
            {
              'id': choice,
              'label': {'en': choice, 'am': 'ሀ'}
            }
        ],
        'correctId': 'a',
        'readingId': 'content.test-pack.story',
        'skill': 'readingComprehension'
      }, references: [
        'content.test-pack.story'
      ]),
      entry('content.test-pack.game', 'gameConfig', {
        'task': 'visualMatching',
        'choices': 2,
        'length': 2,
        'items': [id]
      }, references: [
        id
      ]),
      entry('content.test-pack.translation', 'translation', {
        'key': 'content.test-pack.title',
        'text': {'en': 'Synthetic', 'am': 'ሀ'}
      }),
      entry('content.test-pack.prerequisite', 'prerequisite', {
        'before': id,
        'after': base.glyphs[1].reference.itemId,
        'skill': 'visualMatching'
      }, references: [
        id,
        base.glyphs[1].reference.itemId
      ]),
      lesson(),
    ];
    final pack = withEntries(records);
    expect(pack.entries.length, 9);
    expect(pack.approvedLessons, isEmpty);
    for (final record in records) {
      final changed = {
        ...record,
        'data': {...contentObject(record['data']), 'unexpected': true}
      };
      expect(() => ContentEntry.fromJson(changed, packageId: 'test-pack'),
          throwsFormatException);
    }
  });
  test('review requires exact hash, real calendar date and complete provenance',
      () {
    final pack = ContentPackage.fromJson(draft());
    final options = reviewOptions(pack.contentHash);
    expect(
        () => ContentEditor.run('approve', pack.encode(),
            options: {...options, 'hash': '0' * 64}),
        throwsFormatException);
    expect(
        () => ContentEditor.run('approve', pack.encode(),
            options: {...options, 'at': '2026-02-31T12:00:00Z'}),
        throwsFormatException);
    expect(
        () => ContentEditor.run('approve', pack.encode(),
            options: {...options}..remove('reviewer')),
        throwsFormatException);
  });
  test(
      'edit/version/reject retain explicit history and invalidate publication review',
      () {
    final pack = ContentPackage.fromJson(draft());
    final approved = ContentPackage.decode(ContentEditor.run(
            'approve', pack.encode(),
            options: reviewOptions(pack.contentHash))
        .text);
    expect(approved.review.approved, isTrue);
    final next = ContentPackage.decode(ContentEditor.run(
        'version', approved.encode(),
        options: {'number': '2'}).text);
    expect(next.version, 2);
    expect(next.review.approved, isFalse);
    expect(
        () => ContentEditor.run('version', next.encode(),
            options: {'number': '2'}),
        throwsFormatException);
    final rejected = ContentPackage.decode(ContentEditor.run(
        'reject', next.encode(), options: {
      ...reviewOptions(next.contentHash),
      'reason': 'Synthetic rejection'
    }).text);
    expect(rejected.review.reason, 'Synthetic rejection');
    expect(rejected.requireApprovedActivation, throwsFormatException);
  });
  test('CLI import/export is canonical; preview/review do not write', () {
    final pack = ContentPackage.fromJson(draft());
    for (final command in ['import', 'export']) {
      expect(ContentEditor.run(command, pack.encode()).text, pack.encode());
    }
    for (final command in ['preview', 'review']) {
      final result = ContentEditor.run(command, pack.encode());
      expect(result.writes, isFalse);
      expect(jsonDecode(result.text)['contentHash'], pack.contentHash);
    }
    expect(
        () => ContentEditor.run('export', pack.encode(),
            options: {'typo': 'yes'}),
        throwsFormatException);
  });
  test('executable/malformed asset rejected before review', () {
    final asset = entry('content.test-pack.image', 'image', {
      'mime': 'image/svg+xml',
      'bytes': 8,
      'dataBase64': 'YWJjZGVmZ2g=',
      'sha256': '0' * 64,
      'license': {'id': 'test', 'reference': 'Synthetic'},
      'alt': {'en': 'Test', 'am': 'ሀ'},
      'width': 1,
      'height': 1,
    });
    expect(() => withEntries([asset]), throwsFormatException);
    (asset['data'] as Map)['mime'] = 'image/png';
    expect(() => withEntries([asset]), throwsFormatException);
  });
  test('approved lessons require full transitive reviewed core dependencies',
      () {
    final raw = lesson();
    final parsed = ContentEntry.fromJson(raw, packageId: 'test-pack');
    raw['review'] = {
      'status': 'approved',
      'reviewer': 'synthetic-test-reviewer',
      'reference': 'Synthetic only',
      'reviewedAt': '2026-12-18T12:00:00Z',
      'contentHash': parsed.contentHash
    };
    expect(() => withEntries([raw]), throwsFormatException);
  });
  test('authored lesson cycles cannot enter even as drafts', () {
    final a = lesson(prerequisites: ['content.test-pack.second']);
    final b = lesson(prerequisites: ['content.test-pack.first']);
    b['id'] = 'content.test-pack.second';
    expect(() => withEntries([a, b]), throwsFormatException);
  });
  test('reviewed lesson can be authored without changing Flutter code', () {
    final family = base.families.first;
    final selected = <CurriculumCatalogItem>[
      family,
      ...base.glyphs
          .where((g) => g.familyReference.itemId == family.reference.itemId),
      ...base.orders,
    ];
    final records = <Map<String, Object?>>[];
    for (final item in selected) {
      final value = switch (item) {
        FidelGlyphDefinition(:final glyph) => glyph,
        FidelFamilyDefinition(:final rootCodePoint) =>
          String.fromCharCode(rootCodePoint),
        FidelOrderDefinition(:final ordinal) => '$ordinal',
      };
      final raw = entry(item.reference.itemId, 'reference',
          {'itemId': item.reference.itemId, 'value': value});
      final parsed = ContentEntry.fromJson(raw, packageId: 'test-pack');
      raw['review'] = {
        'status': 'approved',
        'reviewer': 'synthetic-test-reviewer',
        'reference': 'Synthetic only',
        'reviewedAt': '2026-12-18T12:00:00Z',
        'contentHash': parsed.contentHash
      };
      records.add(raw);
    }
    var pack = withEntries([...records, lesson()]);
    pack = ContentPackage.decode(ContentEditor.run('approve', pack.encode(),
            options: reviewOptions(
                pack.entries['content.test-pack.first']!.contentHash,
                id: 'content.test-pack.first'))
        .text);
    pack = ContentPackage.decode(ContentEditor.run('approve', pack.encode(),
            options: reviewOptions(pack.contentHash))
        .text);
    pack.requireApprovedActivation();
    expect(pack.approvedLessons.single.lessonItems, [glyph.reference.itemId]);
    expect(pack.toCatalog().approvedLessons.single.items.single.itemId,
        glyph.reference.itemId);
    expect(() => pack.entries.clear(), throwsUnsupportedError);
    expect(() => pack.approvedLessons.single.data['items'] = [],
        throwsUnsupportedError);
    final modified = pack.toJson();
    modified['version'] = 2;
    expect(() => ContentPackage.fromJson(modified), throwsFormatException);
  });
}
