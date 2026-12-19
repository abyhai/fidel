import 'package:fidel_kids/core/content/content_entry.dart';
import 'package:fidel_kids/core/content/content_package.dart';
import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';

/// Only engineering tests use this synthetic approval. Never bundled by the app.
ContentPackage reviewedContentFixture(
    {int version = 1, String title = 'Synthetic test lesson'}) {
  final base = VersionedFidelCatalog.current;
  final family = base.families.first;
  const source = [
    {'id': 'synthetic', 'reference': 'Engineering test only', 'revision': '1'}
  ];
  Map<String, Object?> approve(Map<String, Object?> raw, String hash) => {
        ...raw,
        'review': {
          'status': 'approved',
          'reviewer': 'synthetic-test-reviewer',
          'reference': 'NOT educational approval',
          'reviewedAt': '2026-12-18T12:00:00Z',
          'contentHash': hash
        },
      };
  Map<String, Object?> record(String id, String kind, Map<String, Object?> data,
      [List<String> refs = const []]) {
    final raw = <String, Object?>{
      'id': id,
      'kind': kind,
      'version': version,
      'data': data,
      'references': refs,
      'provenance': source,
      'review': {'status': 'draft'}
    };
    return approve(
        raw, ContentEntry.fromJson(raw, packageId: 'synthetic').contentHash);
  }

  final entries = [
    for (final item in <CurriculumCatalogItem>[
      family,
      ...base.glyphs
          .where((g) => g.familyReference.itemId == family.reference.itemId),
      ...base.orders
    ])
      record(item.reference.itemId, 'reference', {
        'itemId': item.reference.itemId,
        'value': switch (item) {
          FidelGlyphDefinition(:final glyph) => glyph,
          FidelFamilyDefinition(:final rootCodePoint) =>
            String.fromCharCode(rootCodePoint),
          FidelOrderDefinition(:final ordinal) => '$ordinal',
        }
      }),
    record('content.synthetic.lesson', 'lesson', {
      'title': {'en': title, 'am': 'ሀ'},
      'items': [base.glyphs.first.reference.itemId],
      'gameConfigId': null,
      'prerequisites': <String>[],
      'ageBands': ['toddler', 'preschool', 'earlyReader']
    }, [
      base.glyphs.first.reference.itemId
    ]),
  ];
  final raw = <String, Object?>{
    'kind': 'fidel-content-package',
    'schemaVersion': '1',
    'packageId': 'synthetic',
    'version': version,
    'baseVersion': base.version,
    'engineVersion': contentEngineVersion,
    'minimumAppVersion': contentAppVersion,
    'provenance': source,
    'entries': entries,
    'review': {'status': 'draft'}
  };
  return ContentPackage.fromJson(
      approve(raw, ContentPackage.fromJson(raw).contentHash));
}
