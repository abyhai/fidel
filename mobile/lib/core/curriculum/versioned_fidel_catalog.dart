import 'curriculum_metadata.dart';
import 'curriculum_reference.dart';
import 'fidel_catalog.dart';

sealed class CurriculumCatalogItem {
  const CurriculumCatalogItem({
    required this.reference,
    required this.metadata,
  });

  final CurriculumItemReference reference;
  final CurriculumReviewMetadata metadata;
}

final class FidelOrderDefinition extends CurriculumCatalogItem {
  const FidelOrderDefinition({
    required super.reference,
    required super.metadata,
    required this.ordinal,
  });

  /// Existing order position, from one to seven. No pronunciation is implied.
  final int ordinal;
}

final class FidelFamilyDefinition extends CurriculumCatalogItem {
  FidelFamilyDefinition({
    required super.reference,
    required super.metadata,
    required this.rootCodePoint,
    required Iterable<CurriculumItemReference> glyphReferences,
  }) : glyphReferences = List.unmodifiable(glyphReferences);

  final int rootCodePoint;
  final List<CurriculumItemReference> glyphReferences;
}

final class FidelGlyphDefinition extends CurriculumCatalogItem {
  const FidelGlyphDefinition({
    required super.reference,
    required super.metadata,
    required this.glyph,
    required this.familyReference,
    required this.orderReference,
  });

  /// The unchanged Unicode string used by existing aggregate storage and games.
  final String glyph;
  final CurriculumItemReference familyReference;
  final CurriculumItemReference orderReference;
}

/// A future reviewed selection of catalog items, without a learning algorithm.
/// The inherited catalog deliberately defines no lessons or beginner sequence.
final class CurriculumLessonDefinition {
  CurriculumLessonDefinition({
    required this.id,
    required Iterable<CurriculumItemReference> items,
    required this.metadata,
  }) : items = List.unmodifiable(items);

  final String id;
  final List<CurriculumItemReference> items;
  final CurriculumReviewMetadata metadata;
}

enum CurriculumValidationCode {
  invalidReference,
  duplicateId,
  invalidInventory,
  brokenReference,
  invalidMetadata,
  missingReviewEvidence,
  unapprovedDependency,
}

final class CurriculumValidationIssue {
  const CurriculumValidationIssue(this.code, this.location, this.message);

  final CurriculumValidationCode code;
  final String location;
  final String message;

  @override
  String toString() => '${code.name} at $location: $message';
}

/// Versioned metadata around the existing inventory. Games and persistence keep
/// using [FidelCatalog] and glyph strings until their own reviewed integration.
final class VersionedFidelCatalog {
  VersionedFidelCatalog({
    required this.version,
    required Iterable<FidelFamilyDefinition> families,
    required Iterable<FidelGlyphDefinition> glyphs,
    required Iterable<FidelOrderDefinition> orders,
    Iterable<CurriculumLessonDefinition> lessons = const [],
  })  : families = List.unmodifiable(families),
        glyphs = List.unmodifiable(glyphs),
        orders = List.unmodifiable(orders),
        lessons = List.unmodifiable(lessons);

  static const currentVersion = 'fidel-core-1';
  static final current = _inheritedInventory();

  final String version;
  final List<FidelFamilyDefinition> families;
  final List<FidelGlyphDefinition> glyphs;
  final List<FidelOrderDefinition> orders;
  final List<CurriculumLessonDefinition> lessons;

  Iterable<CurriculumCatalogItem> get items sync* {
    yield* families;
    yield* glyphs;
    yield* orders;
  }

  CurriculumCatalogItem? resolve(CurriculumItemReference reference) {
    reference.validate();
    if (reference.curriculumVersion != version) return null;
    return items.where((item) => item.reference == reference).firstOrNull;
  }

  /// Invalid metadata fails closed; draft items never become approved lessons.
  List<CurriculumLessonDefinition> get approvedLessons {
    requireValid();
    return List.unmodifiable(
      lessons.where(
        (lesson) => lesson.metadata.status == CurriculumReviewStatus.approved,
      ),
    );
  }

  List<CurriculumValidationIssue> validate() => _CatalogValidator(this).run();

  void requireValid() {
    final issues = validate();
    if (issues.isNotEmpty) {
      throw FormatException('Invalid curriculum catalog: ${issues.join('; ')}');
    }
  }

  static String familyId(int rootCodePoint) =>
      'fidel.family.u${rootCodePoint.toRadixString(16).padLeft(4, '0')}';

  static String glyphId(int codePoint) =>
      'fidel.glyph.u${codePoint.toRadixString(16).padLeft(4, '0')}';

  static String orderId(int ordinal) => 'fidel.order.$ordinal';

  static VersionedFidelCatalog _inheritedInventory() {
    final inherited = CurriculumReviewMetadata(
      status: CurriculumReviewStatus.draft,
      provenance: const [
        CurriculumProvenance(
          sourceId: 'fidel-repository-core-inventory',
          sourceReference: 'mobile/lib/core/curriculum/fidel_catalog.dart',
          sourceRevision: '0a8f43a3ceba57cca271fb74f49fc3c4fcb7c1c1',
        ),
      ],
    );
    CurriculumItemReference reference(CurriculumItemKind kind, String id) =>
        CurriculumItemReference(
          curriculumVersion: currentVersion,
          kind: kind,
          itemId: id,
        );
    final orders = [
      for (var ordinal = 1; ordinal <= 7; ordinal++)
        FidelOrderDefinition(
          reference: reference(CurriculumItemKind.order, orderId(ordinal)),
          metadata: inherited,
          ordinal: ordinal,
        ),
    ];
    final families = <FidelFamilyDefinition>[];
    final glyphs = <FidelGlyphDefinition>[];
    for (final family in FidelCatalog.families) {
      final familyReference = reference(
        CurriculumItemKind.family,
        familyId(family.root),
      );
      final glyphReferences = <CurriculumItemReference>[];
      for (var index = 0; index < family.orders.length; index++) {
        final glyphReference = reference(
          CurriculumItemKind.glyph,
          glyphId(family.root + index),
        );
        glyphReferences.add(glyphReference);
        glyphs.add(
          FidelGlyphDefinition(
            reference: glyphReference,
            metadata: inherited,
            glyph: family.orders[index],
            familyReference: familyReference,
            orderReference: orders[index].reference,
          ),
        );
      }
      families.add(
        FidelFamilyDefinition(
          reference: familyReference,
          metadata: inherited,
          rootCodePoint: family.root,
          glyphReferences: glyphReferences,
        ),
      );
    }
    final catalog = VersionedFidelCatalog(
      version: currentVersion,
      families: families,
      glyphs: glyphs,
      orders: orders,
    );
    catalog.requireValid();
    return catalog;
  }
}

final class _CatalogValidator {
  _CatalogValidator(this.catalog);

  final VersionedFidelCatalog catalog;
  final issues = <CurriculumValidationIssue>[];
  final byId = <String, CurriculumCatalogItem>{};

  void add(CurriculumValidationCode code, String location, String message) =>
      issues.add(CurriculumValidationIssue(code, location, message));

  List<CurriculumValidationIssue> run() {
    if (!RegExp(r'^[a-z0-9]+(?:[._-][a-z0-9]+)*$').hasMatch(catalog.version)) {
      add(CurriculumValidationCode.invalidReference, 'catalog',
          'Invalid version.');
    }
    if (catalog.families.length != 33 ||
        catalog.glyphs.length != 231 ||
        catalog.orders.length != 7) {
      add(CurriculumValidationCode.invalidInventory, 'catalog',
          'Core inventory requires 33 families, 231 glyphs and seven orders.');
    }
    for (final item in catalog.items) {
      final id = item.reference.itemId;
      checkReference(item.reference, id);
      if (byId.containsKey(id)) {
        add(CurriculumValidationCode.duplicateId, id, 'Duplicate item ID.');
      } else {
        byId[id] = item;
      }
      checkMetadata(item.metadata, id);
    }
    final roots = <int>{};
    for (final family in catalog.families) {
      final id = family.reference.itemId;
      if (family.reference.kind != CurriculumItemKind.family ||
          id != VersionedFidelCatalog.familyId(family.rootCodePoint) ||
          !roots.add(family.rootCodePoint) ||
          family.glyphReferences.length != 7) {
        add(CurriculumValidationCode.invalidInventory, id,
            'Invalid family identity, root or seven-order membership.');
      }
      for (var index = 0; index < family.glyphReferences.length; index++) {
        final target = resolve(family.glyphReferences[index], id);
        if (target is! FidelGlyphDefinition ||
            target.familyReference != family.reference ||
            target.reference.itemId !=
                VersionedFidelCatalog.glyphId(family.rootCodePoint + index) ||
            target.orderReference.itemId !=
                VersionedFidelCatalog.orderId(index + 1)) {
          add(CurriculumValidationCode.brokenReference, id,
              'Family membership must preserve the existing glyph/order mapping.');
        }
      }
    }
    final ordinals = <int>{};
    for (final order in catalog.orders) {
      if (order.reference.kind != CurriculumItemKind.order ||
          order.ordinal < 1 ||
          order.ordinal > 7 ||
          !ordinals.add(order.ordinal) ||
          order.reference.itemId !=
              VersionedFidelCatalog.orderId(order.ordinal)) {
        add(CurriculumValidationCode.invalidInventory, order.reference.itemId,
            'Invalid or duplicate order position.');
      }
    }
    final legacyGlyphs = <String>{};
    for (final glyph in catalog.glyphs) {
      final id = glyph.reference.itemId;
      final runes = glyph.glyph.runes.toList();
      if (glyph.reference.kind != CurriculumItemKind.glyph ||
          runes.length != 1 ||
          (runes.length == 1 &&
              id != VersionedFidelCatalog.glyphId(runes.single)) ||
          !legacyGlyphs.add(glyph.glyph)) {
        add(CurriculumValidationCode.invalidInventory, id,
            'Glyph identity must preserve a unique legacy Unicode glyph.');
      }
      final family = resolve(glyph.familyReference, id);
      final order = resolve(glyph.orderReference, id);
      if (family is! FidelFamilyDefinition ||
          order is! FidelOrderDefinition ||
          !family.glyphReferences.contains(glyph.reference)) {
        add(CurriculumValidationCode.brokenReference, id,
            'Glyph family/order reference is invalid or not reciprocal.');
      }
    }
    final inheritedRoots = FidelCatalog.roots.toSet();
    final inheritedGlyphs =
        FidelCatalog.families.expand((family) => family.orders).toSet();
    if (roots.length != inheritedRoots.length ||
        !roots.containsAll(inheritedRoots) ||
        legacyGlyphs.length != inheritedGlyphs.length ||
        !legacyGlyphs.containsAll(inheritedGlyphs)) {
      add(CurriculumValidationCode.invalidInventory, 'catalog',
          'Every inherited core family and legacy glyph must be retained exactly.');
    }
    final lessonIds = <String>{};
    for (final lesson in catalog.lessons) {
      if (!RegExp(r'^fidel\.lesson\.[a-z0-9]+(?:[._-][a-z0-9]+)*$')
              .hasMatch(lesson.id) ||
          !lessonIds.add(lesson.id)) {
        add(CurriculumValidationCode.duplicateId, lesson.id,
            'Invalid or duplicate lesson ID.');
      }
      checkMetadata(lesson.metadata, lesson.id);
      if (lesson.items.isEmpty ||
          lesson.items.toSet().length != lesson.items.length) {
        add(CurriculumValidationCode.invalidInventory, lesson.id,
            'A lesson needs a nonempty selection without duplicate references.');
      }
      for (final reference in lesson.items) {
        final target = resolve(reference, lesson.id);
        if (lesson.metadata.status == CurriculumReviewStatus.approved &&
            target != null &&
            !hasApprovedDependencies(target)) {
          add(CurriculumValidationCode.unapprovedDependency, lesson.id,
              'An approved lesson cannot select a draft item.');
        }
      }
    }
    return List.unmodifiable(issues);
  }

  bool hasApprovedDependencies(CurriculumCatalogItem root) {
    final pending = <CurriculumCatalogItem>[root];
    final visited = <CurriculumItemReference>{};
    while (pending.isNotEmpty) {
      final item = pending.removeLast();
      if (!visited.add(item.reference)) continue;
      if (item.metadata.status != CurriculumReviewStatus.approved) return false;
      final dependencies = switch (item) {
        FidelFamilyDefinition() => item.glyphReferences,
        FidelGlyphDefinition() => [item.familyReference, item.orderReference],
        FidelOrderDefinition() => <CurriculumItemReference>[],
      };
      for (final reference in dependencies) {
        final dependency = byId[reference.itemId];
        if (dependency == null || dependency.reference != reference) {
          return false;
        }
        pending.add(dependency);
      }
    }
    return true;
  }

  void checkReference(CurriculumItemReference reference, String location) {
    try {
      reference.validate();
      if (reference.curriculumVersion != catalog.version) {
        throw const FormatException('Reference belongs to another snapshot.');
      }
    } on FormatException catch (error) {
      add(CurriculumValidationCode.invalidReference, location, error.message);
    }
  }

  CurriculumCatalogItem? resolve(
      CurriculumItemReference reference, String location) {
    checkReference(reference, location);
    final target = byId[reference.itemId];
    if (target == null || target.reference != reference) {
      add(CurriculumValidationCode.brokenReference, location,
          'Unknown catalog reference ${reference.itemId}.');
      return null;
    }
    return target;
  }

  void checkMetadata(CurriculumReviewMetadata metadata, String location) {
    bool text(String value) => value.trim().isNotEmpty && value == value.trim();
    final sources = <String>{};
    if (metadata.provenance.isEmpty ||
        metadata.provenance.any((source) =>
            !text(source.sourceId) ||
            !text(source.sourceReference) ||
            !text(source.sourceRevision) ||
            !sources.add(source.sourceId))) {
      add(CurriculumValidationCode.invalidMetadata, location,
          'Provenance needs unique source IDs, source references and revisions.');
    }
    final evidenceIds = <String>{};
    for (final evidence in metadata.reviewEvidence) {
      if (!text(evidence.evidenceId) ||
          !evidenceIds.add(evidence.evidenceId) ||
          !text(evidence.reviewerId) ||
          !text(evidence.evidenceReference) ||
          evidence.contentVersion != catalog.version ||
          !evidence.reviewedAt.isUtc) {
        add(
            CurriculumValidationCode.invalidMetadata,
            location,
            'Review evidence needs a reviewer, unique evidence ID, reference, '
            'matching content version and UTC review date.');
      }
    }
    if (metadata.status == CurriculumReviewStatus.approved &&
        metadata.reviewEvidence.isEmpty) {
      add(CurriculumValidationCode.missingReviewEvidence, location,
          'Approved content requires recorded review evidence.');
    }
  }
}
