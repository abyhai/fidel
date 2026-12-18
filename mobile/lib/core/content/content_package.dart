import '../curriculum/versioned_fidel_catalog.dart';
import 'content_entry.dart';
import 'content_json.dart';
import 'content_review.dart';

const contentEngineVersion = 'fidel-content.1';
const contentAppVersion = '0.3.0';

/// Versioned data only. References retain the installed curriculum's identity;
/// importing cannot reinterpret a previously recorded glyph or skill.
final class ContentPackage {
  ContentPackage._(
      this.id,
      this.version,
      this.baseVersion,
      this.minimumAppVersion,
      this.engineVersion,
      this.sources,
      this.entries,
      this.review);
  static const maximumBytes = 4 * 1024 * 1024;
  final String id, baseVersion, minimumAppVersion, engineVersion;
  final int version;
  final List<ContentSource> sources;
  final Map<String, ContentEntry> entries;
  final ContentReview review;
  factory ContentPackage.decode(String text) => ContentPackage.fromJson(
      decodeContentJson(text, maximumBytes: maximumBytes));
  factory ContentPackage.fromJson(Object? value) {
    final map = contentObject(value, {
      'kind',
      'schemaVersion',
      'packageId',
      'version',
      'baseVersion',
      'minimumAppVersion',
      'engineVersion',
      'provenance',
      'entries',
      'review'
    });
    if (map['kind'] != 'fidel-content-package' || map['schemaVersion'] != '1') {
      throw const FormatException('Unsupported content package schema');
    }
    final id = contentText(map['packageId'], maximum: 64);
    if (!RegExp(r'^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$').hasMatch(id)) {
      throw const FormatException('Invalid package ID');
    }
    final version = contentInteger(map['version'], minimum: 1);
    final base = contentText(map['baseVersion'], maximum: 100);
    if (base != VersionedFidelCatalog.currentVersion) {
      throw const FormatException(
          'Package would change installed curriculum identity');
    }
    final minimum = contentText(map['minimumAppVersion'], maximum: 30);
    _version(minimum);
    final engine = contentIdentifier(map['engineVersion']);
    final sources = ContentSource.list(map['provenance']);
    final entries = <String, ContentEntry>{};
    for (final raw in contentList(map['entries'], maximum: 1024)) {
      final entry = ContentEntry.fromJson(raw, packageId: id);
      if (entries.containsKey(entry.id)) {
        throw const FormatException('Duplicate content record ID');
      }
      entries[entry.id] = entry;
    }
    final draft = ContentPackage._(id, version, base, minimum, engine, sources,
        Map.unmodifiable(entries), const ContentReview.draft());
    draft._validateDependencies();
    // Reuse the core validator for approved lessons and full transitive family,
    // glyph/order review requirements; no blanket approval is synthesized.
    draft.toCatalog().requireValid();
    final review =
        ContentReview.fromJson(map['review'], expectedHash: draft.contentHash);
    if (review.approved &&
        entries.values.any((entry) => !entry.review.approved)) {
      throw const FormatException(
          'Approved package contains unapproved records');
    }
    return ContentPackage._(id, version, base, minimum, engine, sources,
        Map.unmodifiable(entries), review);
  }
  Map<String, Object?> get body => {
        'kind': 'fidel-content-package',
        'schemaVersion': '1',
        'packageId': id,
        'version': version,
        'baseVersion': baseVersion,
        'minimumAppVersion': minimumAppVersion,
        'engineVersion': engineVersion,
        'provenance': sources.map((source) => source.toJson()).toList(),
        'entries': entries.values.map((entry) => entry.toJson()).toList(),
      };
  String get contentHash => contentSha256(body);
  Map<String, Object?> toJson() => {...body, 'review': review.toJson()};
  String encode() => canonicalContentJson(toJson());
  String get identity => '$id.$version';
  List<ContentEntry> get approvedLessons =>
      List.unmodifiable(entries.values.where((entry) =>
          review.approved &&
          entry.kind == ContentKind.lesson &&
          entry.review.approved));

  void requireCompatible() {
    if (engineVersion != contentEngineVersion) {
      throw const FormatException('Content engine is not supported');
    }
    final minimum = _version(minimumAppVersion),
        current = _version(contentAppVersion);
    for (var i = 0; i < 3; i++) {
      if (minimum[i] > current[i]) {
        throw const FormatException('Content requires a newer app');
      }
      if (minimum[i] < current[i]) break;
    }
  }

  void requireApprovedActivation() {
    requireCompatible();
    if (!review.approved) {
      throw const FormatException('Content package still needs review');
    }
  }

  VersionedFidelCatalog toCatalog() {
    final base = VersionedFidelCatalog.current;
    metadata(CurriculumCatalogItem item) =>
        entries[item.reference.itemId]?.review.toCurriculumMetadata(
            entries[item.reference.itemId]!.sources,
            version: base.version,
            evidenceId:
                '$id.${entries[item.reference.itemId]!.version}.${item.reference.itemId}') ??
        item.metadata;
    return VersionedFidelCatalog(
      version: base.version,
      families: base.families.map((family) => FidelFamilyDefinition(
          reference: family.reference,
          metadata: metadata(family),
          rootCodePoint: family.rootCodePoint,
          glyphReferences: family.glyphReferences)),
      glyphs: base.glyphs.map((glyph) => FidelGlyphDefinition(
          reference: glyph.reference,
          metadata: metadata(glyph),
          glyph: glyph.glyph,
          familyReference: glyph.familyReference,
          orderReference: glyph.orderReference)),
      orders: base.orders.map((order) => FidelOrderDefinition(
          reference: order.reference,
          metadata: metadata(order),
          ordinal: order.ordinal)),
      lessons: entries.values
          .where((entry) => entry.kind == ContentKind.lesson)
          .map((entry) => CurriculumLessonDefinition(
              id: 'fidel.lesson.${entry.id.substring('content.'.length)}',
              items: entry.lessonItems.map((id) => base.glyphs
                  .singleWhere((glyph) => glyph.reference.itemId == id)
                  .reference),
              metadata: entry.review.toCurriculumMetadata(entry.sources,
                  version: base.version,
                  evidenceId: '${entry.id}.${entry.version}'))),
    );
  }

  void _validateDependencies() {
    final base = {
      for (final item in VersionedFidelCatalog.current.items)
        item.reference.itemId: item
    };
    for (final entry in entries.values) {
      for (final id in entry.references) {
        final dependency = entries[id];
        if (dependency == null && !base.containsKey(id)) {
          throw const FormatException('Unresolved content reference');
        }
        if (entry.review.approved &&
            (dependency == null || !dependency.review.approved)) {
          throw const FormatException(
              'Approved record depends on draft content');
        }
      }
      void kind(Object? id, Set<ContentKind> allowed) {
        if (id == null) return;
        if (!allowed.contains(entries[id]?.kind)) {
          throw const FormatException('Content dependency has the wrong kind');
        }
      }

      switch (entry.kind) {
        case ContentKind.exception:
          kind(entry.data['ruleId'], {ContentKind.rule});
        case ContentKind.vocabulary:
          kind(entry.data['illustrationId'], {ContentKind.image});
        case ContentKind.reading:
          for (final raw in contentList(entry.data['pages'])) {
            final page = contentObject(raw);
            kind(page['illustrationId'], {ContentKind.image});
            kind(page['audioId'], {ContentKind.audio});
          }
        case ContentKind.question:
          kind(entry.data['readingId'], {ContentKind.reading});
        case ContentKind.lesson:
          kind(entry.data['gameConfigId'], {ContentKind.gameConfig});
          final config = entries[entry.data['gameConfigId']];
          if (config != null &&
              !entry.lessonItems
                  .every(contentIds(config.data['items']).contains)) {
            throw const FormatException(
                'Lesson targets differ from game configuration');
          }
          for (final id in contentIds(entry.data['prerequisites'])) {
            kind(id, {ContentKind.lesson});
          }
        case ContentKind.prerequisite:
          for (final id in [entry.data['before'], entry.data['after']]) {
            if (entries[id] != null) kind(id, {ContentKind.reference});
          }
        default:
          break;
      }
    }
    // Reference overlays have the original catalog's intentional family cycles;
    // authored lesson/prerequisite dependency cycles are rejected separately.
    final lessonEdges = <String, List<String>>{
      for (final entry
          in entries.values.where((entry) => entry.kind == ContentKind.lesson))
        entry.id: contentIds(entry.data['prerequisites']),
    };
    final prerequisites = <String, List<String>>{};
    for (final entry in entries.values
        .where((entry) => entry.kind == ContentKind.prerequisite)) {
      prerequisites
          .putIfAbsent(entry.data['after'] as String, () => [])
          .add(entry.data['before'] as String);
    }
    _acyclic(lessonEdges);
    _acyclic(prerequisites);
  }

  static void _acyclic(Map<String, List<String>> edges) {
    final visiting = <String>{}, done = <String>{};
    void visit(String id) {
      if (done.contains(id)) return;
      if (!visiting.add(id)) {
        throw const FormatException('Cyclic content prerequisites');
      }
      for (final target in edges[id] ?? <String>[]) {
        visit(target);
      }
      visiting.remove(id);
      done.add(id);
    }

    for (final id in edges.keys) {
      visit(id);
    }
  }

  static List<int> _version(String text) {
    if (!RegExp(r'^(?:0|[1-9]\d{0,4})\.(?:0|[1-9]\d{0,4})\.(?:0|[1-9]\d{0,4})$')
        .hasMatch(text)) {
      throw const FormatException('Invalid minimum app version');
    }
    return text.split('.').map(int.parse).toList();
  }
}
