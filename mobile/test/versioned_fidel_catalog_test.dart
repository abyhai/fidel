import 'package:fidel_kids/core/curriculum/curriculum_metadata.dart';
import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/curriculum/fidel_catalog.dart';
import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final current = VersionedFidelCatalog.current;

  test('snapshot preserves the exact inherited roots, order and glyph keys',
      () {
    const roots = [
      0x1200,
      0x1208,
      0x1218,
      0x1230,
      0x1260,
      0x1210,
      0x1220,
      0x1228,
      0x1238,
      0x1240,
      0x1270,
      0x1278,
      0x1280,
      0x1290,
      0x1298,
      0x12a0,
      0x12a8,
      0x12b8,
      0x12c8,
      0x12d0,
      0x12d8,
      0x12e0,
      0x12e8,
      0x12f0,
      0x1300,
      0x1308,
      0x1320,
      0x1328,
      0x1330,
      0x1338,
      0x1340,
      0x1348,
      0x1350,
    ];
    expect(current.version, 'fidel-core-1');
    expect(current.families.map((family) => family.rootCodePoint), roots);
    expect(current.glyphs.map((glyph) => glyph.glyph),
        FidelCatalog.families.expand((family) => family.orders));
    expect(current.items, hasLength(271));
    expect(current.glyphs.map((glyph) => glyph.glyph).toSet(), hasLength(231));
    expect(current.orders.map((order) => order.ordinal), [1, 2, 3, 4, 5, 6, 7]);
    expect(current.validate(), isEmpty);
    expect(current.requireValid, returnsNormally);
  });

  test('identity derives from Unicode rather than mutable display position',
      () {
    expect(current.families.first.reference.itemId, 'fidel.family.u1200');
    expect(current.glyphs.last.reference.itemId, 'fidel.glyph.u1356');
    expect(current.orders.last.reference.itemId, 'fidel.order.7');
    final reordered = copyCatalog(current,
        families: current.families.reversed,
        glyphs: current.glyphs.reversed,
        orders: current.orders.reversed);
    expect(reordered.validate(), isEmpty);
    for (final item in current.items) {
      expect(reordered.resolve(item.reference), same(item));
    }
  });

  test('all inherited metadata is draft with recorded repository provenance',
      () {
    for (final item in current.items) {
      expect(item.metadata.status, CurriculumReviewStatus.draft);
      expect(item.metadata.reviewEvidence, isEmpty);
      final source = item.metadata.provenance.single;
      expect(source.sourceReference,
          'mobile/lib/core/curriculum/fidel_catalog.dart');
      expect(source.sourceRevision, '0a8f43a3ceba57cca271fb74f49fc3c4fcb7c1c1');
    }
    expect(current.lessons, isEmpty);
    expect(current.approvedLessons, isEmpty);
  });

  test('collections cannot mutate catalog inventory or review metadata', () {
    expect(() => current.families.clear(), throwsUnsupportedError);
    expect(() => current.glyphs.clear(), throwsUnsupportedError);
    expect(() => current.orders.clear(), throwsUnsupportedError);
    expect(() => current.lessons.clear(), throwsUnsupportedError);
    expect(() => current.families.first.glyphReferences.clear(),
        throwsUnsupportedError);
    expect(() => current.glyphs.first.metadata.provenance.clear(),
        throwsUnsupportedError);
    expect(() => current.glyphs.first.metadata.reviewEvidence.clear(),
        throwsUnsupportedError);
  });

  test('lookup rejects malformed syntax and does not resolve another snapshot',
      () {
    expect(current.resolve(current.glyphs.first.reference),
        same(current.glyphs.first));
    expect(
        current.resolve(const CurriculumItemReference(
          curriculumVersion: 'fidel-core-2',
          kind: CurriculumItemKind.glyph,
          itemId: 'fidel.glyph.u1200',
        )),
        isNull);
    expect(
        current.resolve(const CurriculumItemReference(
          curriculumVersion: 'fidel-core-1',
          kind: CurriculumItemKind.glyph,
          itemId: 'fidel.glyph.u1207',
        )),
        isNull);
    expect(
        () => current.resolve(const CurriculumItemReference(
              curriculumVersion: 'fidel-core-1',
              kind: CurriculumItemKind.glyph,
              itemId: 'fidel.family.u1200',
            )),
        throwsFormatException);
  });

  test('duplicate IDs in each core collection are reported', () {
    for (final malformed in [
      copyCatalog(current, families: [
        current.families.first,
        ...current.families.skip(1),
        current.families.first
      ]),
      copyCatalog(current, glyphs: [...current.glyphs, current.glyphs.first]),
      copyCatalog(current, orders: [...current.orders, current.orders.first]),
    ]) {
      expect(codes(malformed), contains(CurriculumValidationCode.duplicateId));
      expect(malformed.requireValid, throwsFormatException);
    }
  });

  test(
      'missing core inventory, duplicated glyphs and order mismatches are rejected',
      () {
    expect(codes(copyCatalog(current, glyphs: current.glyphs.skip(1))),
        contains(CurriculumValidationCode.invalidInventory));
    final duplicate =
        glyphCopy(current.glyphs[1], glyph: current.glyphs[0].glyph);
    expect(
        codes(copyCatalog(current, glyphs: [
          current.glyphs.first,
          duplicate,
          ...current.glyphs.skip(2)
        ])),
        contains(CurriculumValidationCode.invalidInventory));
    final mismatched =
        glyphCopy(current.glyphs.first, order: current.orders[1].reference);
    expect(
        codes(copyCatalog(current,
            glyphs: [mismatched, ...current.glyphs.skip(1)])),
        contains(CurriculumValidationCode.brokenReference));
  });

  test('unknown, cross-kind and cross-version relationships are rejected', () {
    for (final reference in [
      const CurriculumItemReference(
          curriculumVersion: 'fidel-core-1',
          kind: CurriculumItemKind.family,
          itemId: 'fidel.family.u1207'),
      current.orders.first.reference,
      const CurriculumItemReference(
          curriculumVersion: 'fidel-core-2',
          kind: CurriculumItemKind.family,
          itemId: 'fidel.family.u1200'),
    ]) {
      final glyph = glyphCopy(current.glyphs.first, family: reference);
      expect(
          codes(
              copyCatalog(current, glyphs: [glyph, ...current.glyphs.skip(1)])),
          contains(CurriculumValidationCode.brokenReference));
    }
  });

  test(
      'self-consistent non-core family replacement cannot pass by preserving counts',
      () {
    // Deliberately unrelated synthetic code points, never catalog content.
    const root = 0x0041;
    CurriculumItemReference reference(CurriculumItemKind kind, String id) =>
        CurriculumItemReference(
            curriculumVersion: current.version, kind: kind, itemId: id);
    final familyReference = reference(
        CurriculumItemKind.family, VersionedFidelCatalog.familyId(root));
    final replacements = [
      for (var index = 0; index < 7; index++)
        FidelGlyphDefinition(
          reference: reference(CurriculumItemKind.glyph,
              VersionedFidelCatalog.glyphId(root + index)),
          metadata: current.glyphs.first.metadata,
          glyph: String.fromCharCode(root + index),
          familyReference: familyReference,
          orderReference: current.orders[index].reference,
        ),
    ];
    final family = FidelFamilyDefinition(
        reference: familyReference,
        metadata: current.families.first.metadata,
        rootCodePoint: root,
        glyphReferences: replacements.map((glyph) => glyph.reference));
    final malformed = copyCatalog(current,
        families: [family, ...current.families.skip(1)],
        glyphs: [...replacements, ...current.glyphs.skip(7)]);
    expect(malformed.families, hasLength(33));
    expect(malformed.glyphs, hasLength(231));
    expect(malformed.orders, hasLength(7));
    final issues = malformed.validate();
    expect(issues.map((issue) => issue.code),
        [CurriculumValidationCode.invalidInventory]);
    expect(issues.single.message, contains('inherited core family'));
    expect(malformed.requireValid, throwsFormatException);
    expect(() => malformed.approvedLessons, throwsFormatException);
  });

  test('family membership must preserve all seven reciprocal legacy positions',
      () {
    final original = current.families.first;
    for (final references in [
      original.glyphReferences.reversed,
      original.glyphReferences.take(6),
      [original.glyphReferences.first, ...original.glyphReferences.take(6)],
      current.families[1].glyphReferences,
    ]) {
      final family = FidelFamilyDefinition(
          reference: original.reference,
          metadata: original.metadata,
          rootCodePoint: original.rootCodePoint,
          glyphReferences: references);
      expect(
          copyCatalog(current, families: [family, ...current.families.skip(1)])
              .validate(),
          isNotEmpty);
    }
  });

  test('approval without review evidence cannot reach lesson selection', () {
    final approvedWithoutEvidence = CurriculumReviewMetadata(
        status: CurriculumReviewStatus.approved,
        provenance: current.glyphs.first.metadata.provenance);
    final malformed = copyCatalog(current, glyphs: [
      glyphCopy(current.glyphs.first, metadata: approvedWithoutEvidence),
      ...current.glyphs.skip(1),
    ]);
    expect(codes(malformed),
        contains(CurriculumValidationCode.missingReviewEvidence));
    expect(() => malformed.approvedLessons, throwsFormatException);
  });

  test(
      'approval evidence must identify reviewer, reference, snapshot and UTC date',
      () {
    final valid = fixtureEvidence();
    final invalid = [
      fixtureEvidence(reviewerId: ''),
      fixtureEvidence(evidenceReference: ' '),
      fixtureEvidence(contentVersion: 'fidel-core-2'),
      fixtureEvidence(reviewedAt: DateTime(2026, 1, 1)),
      fixtureEvidence(evidenceId: ''),
    ];
    for (final evidence in invalid) {
      final metadata = CurriculumReviewMetadata(
          status: CurriculumReviewStatus.approved,
          provenance: current.glyphs.first.metadata.provenance,
          reviewEvidence: [evidence]);
      final malformed = copyCatalog(current, glyphs: [
        glyphCopy(current.glyphs.first, metadata: metadata),
        ...current.glyphs.skip(1)
      ]);
      expect(
          codes(malformed), contains(CurriculumValidationCode.invalidMetadata));
    }
    final duplicate = CurriculumReviewMetadata(
        status: CurriculumReviewStatus.approved,
        provenance: current.glyphs.first.metadata.provenance,
        reviewEvidence: [valid, valid]);
    expect(
        codes(copyCatalog(current, glyphs: [
          glyphCopy(current.glyphs.first, metadata: duplicate),
          ...current.glyphs.skip(1)
        ])),
        contains(CurriculumValidationCode.invalidMetadata));
  });

  test('provenance needs a revision and unique nonempty source records', () {
    for (final provenance in <List<CurriculumProvenance>>[
      [],
      [
        const CurriculumProvenance(
            sourceId: 'source', sourceReference: 'file', sourceRevision: '')
      ],
      [
        ...current.glyphs.first.metadata.provenance,
        ...current.glyphs.first.metadata.provenance
      ],
    ]) {
      final metadata = CurriculumReviewMetadata(
          status: CurriculumReviewStatus.draft, provenance: provenance);
      expect(
          codes(copyCatalog(current, glyphs: [
            glyphCopy(current.glyphs.first, metadata: metadata),
            ...current.glyphs.skip(1)
          ])),
          contains(CurriculumValidationCode.invalidMetadata));
    }
  });

  test('draft lessons remain excluded even when evidence records are present',
      () {
    final lesson = CurriculumLessonDefinition(
        id: 'fidel.lesson.fixture-draft',
        items: [current.glyphs.first.reference],
        metadata: CurriculumReviewMetadata(
          status: CurriculumReviewStatus.draft,
          provenance: current.glyphs.first.metadata.provenance,
          reviewEvidence: [fixtureEvidence()],
        ));
    final catalog = copyCatalog(current, lessons: [lesson]);
    expect(catalog.validate(), isEmpty);
    expect(catalog.approvedLessons, isEmpty);
  });

  test('approved lessons reject draft dependencies, including family members',
      () {
    final metadata = approvedMetadata();
    final lesson = CurriculumLessonDefinition(
        id: 'fidel.lesson.fixture-only',
        items: [current.families.first.reference],
        metadata: metadata);
    final family = current.families.first;
    final partlyApproved = copyCatalog(current, families: [
      FidelFamilyDefinition(
          reference: family.reference,
          metadata: metadata,
          rootCodePoint: family.rootCodePoint,
          glyphReferences: family.glyphReferences),
      ...current.families.skip(1),
    ], lessons: [
      lesson
    ]);
    expect(codes(partlyApproved),
        contains(CurriculumValidationCode.unapprovedDependency));
    expect(() => partlyApproved.approvedLessons, throwsFormatException);
    final approved = withAllMetadata(current, metadata, lessons: [lesson]);
    expect(approved.validate(), isEmpty);
    expect(approved.approvedLessons, [lesson]);
    // Synthetic evidence is confined to this fixture; the bundled catalog stays draft.
    expect(current.approvedLessons, isEmpty);
  });

  test('lesson IDs and references cannot duplicate or target unknown items',
      () {
    CurriculumLessonDefinition lesson(
            String id, List<CurriculumItemReference> items) =>
        CurriculumLessonDefinition(
            id: id, items: items, metadata: current.glyphs.first.metadata);
    final selection =
        lesson('fidel.lesson.fixture', [current.glyphs.first.reference]);
    expect(codes(copyCatalog(current, lessons: [selection, selection])),
        contains(CurriculumValidationCode.duplicateId));
    expect(
        codes(copyCatalog(current,
            lessons: [lesson('fidel.lesson.fixture', [])])),
        contains(CurriculumValidationCode.invalidInventory));
    expect(
        codes(copyCatalog(current, lessons: [
          lesson('fidel.lesson.fixture',
              [current.glyphs.first.reference, current.glyphs.first.reference])
        ])),
        contains(CurriculumValidationCode.invalidInventory));
    expect(
        codes(copyCatalog(current, lessons: [
          lesson('fidel.lesson.fixture', [
            const CurriculumItemReference(
              curriculumVersion: 'fidel-core-1',
              kind: CurriculumItemKind.glyph,
              itemId: 'fidel.glyph.u1207',
            )
          ])
        ])),
        contains(CurriculumValidationCode.brokenReference));
  });
}

Set<CurriculumValidationCode> codes(VersionedFidelCatalog catalog) =>
    catalog.validate().map((issue) => issue.code).toSet();

VersionedFidelCatalog copyCatalog(
  VersionedFidelCatalog source, {
  Iterable<FidelFamilyDefinition>? families,
  Iterable<FidelGlyphDefinition>? glyphs,
  Iterable<FidelOrderDefinition>? orders,
  Iterable<CurriculumLessonDefinition>? lessons,
}) =>
    VersionedFidelCatalog(
        version: source.version,
        families: families ?? source.families,
        glyphs: glyphs ?? source.glyphs,
        orders: orders ?? source.orders,
        lessons: lessons ?? source.lessons);

FidelGlyphDefinition glyphCopy(
  FidelGlyphDefinition source, {
  String? glyph,
  CurriculumItemReference? family,
  CurriculumItemReference? order,
  CurriculumReviewMetadata? metadata,
}) =>
    FidelGlyphDefinition(
        reference: source.reference,
        metadata: metadata ?? source.metadata,
        glyph: glyph ?? source.glyph,
        familyReference: family ?? source.familyReference,
        orderReference: order ?? source.orderReference);

// Test-only review evidence, never shipped in the catalog.
CurriculumReviewEvidence fixtureEvidence({
  String evidenceId = 'fixture-review',
  String reviewerId = 'fixture-reviewer',
  String evidenceReference = 'test-fixture-only',
  String contentVersion = VersionedFidelCatalog.currentVersion,
  DateTime? reviewedAt,
}) =>
    CurriculumReviewEvidence(
        evidenceId: evidenceId,
        reviewerId: reviewerId,
        evidenceReference: evidenceReference,
        contentVersion: contentVersion,
        reviewedAt: reviewedAt ?? DateTime.utc(2026, 1, 1));

CurriculumReviewMetadata approvedMetadata() => CurriculumReviewMetadata(
    status: CurriculumReviewStatus.approved,
    provenance: VersionedFidelCatalog.current.glyphs.first.metadata.provenance,
    reviewEvidence: [fixtureEvidence()]);

VersionedFidelCatalog withAllMetadata(
        VersionedFidelCatalog source, CurriculumReviewMetadata metadata,
        {Iterable<CurriculumLessonDefinition> lessons = const []}) =>
    copyCatalog(source,
        families: source.families.map((family) => FidelFamilyDefinition(
            reference: family.reference,
            metadata: metadata,
            rootCodePoint: family.rootCodePoint,
            glyphReferences: family.glyphReferences)),
        glyphs:
            source.glyphs.map((glyph) => glyphCopy(glyph, metadata: metadata)),
        orders: source.orders.map((order) => FidelOrderDefinition(
            reference: order.reference,
            metadata: metadata,
            ordinal: order.ordinal)),
        lessons: lessons);
