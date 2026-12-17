/// Identity of an existing catalog item, qualified by its content snapshot.
///
/// Item IDs remain stable when a later snapshot changes review metadata. Syntax
/// validation alone does not establish catalog membership or educational review.
enum CurriculumItemKind { family, glyph, order }

final class CurriculumItemReference {
  const CurriculumItemReference({
    required this.curriculumVersion,
    required this.kind,
    required this.itemId,
  });

  // String tags have identical type semantics on native Dart and JavaScript.
  static const schemaVersion = '1';

  final String curriculumVersion;
  final CurriculumItemKind kind;
  final String itemId;

  void validate() {
    if (!RegExp(r'^[a-z0-9]+(?:[._-][a-z0-9]+)*$')
        .hasMatch(curriculumVersion)) {
      throw const FormatException('Invalid curriculum snapshot version.');
    }
    final pattern = switch (kind) {
      CurriculumItemKind.family => r'^fidel\.family\.u[0-9a-f]{4,6}$',
      CurriculumItemKind.glyph => r'^fidel\.glyph\.u[0-9a-f]{4,6}$',
      CurriculumItemKind.order => r'^fidel\.order\.[1-7]$',
    };
    if (!RegExp(pattern).hasMatch(itemId)) {
      throw const FormatException('Invalid curriculum item ID or kind.');
    }
    if (kind != CurriculumItemKind.order) {
      final hex = itemId.substring(itemId.lastIndexOf('.u') + 2);
      final codePoint = int.parse(hex, radix: 16);
      if (codePoint > 0x10ffff ||
          (codePoint >= 0xd800 && codePoint <= 0xdfff) ||
          codePoint.toRadixString(16).padLeft(4, '0') != hex) {
        throw const FormatException('Non-canonical Unicode item ID.');
      }
    }
  }

  Map<String, Object> toJson() {
    validate();
    return {
      'schemaVersion': schemaVersion,
      'curriculumVersion': curriculumVersion,
      'kind': kind.name,
      'itemId': itemId,
    };
  }

  factory CurriculumItemReference.fromJson(Map<String, Object?> json) {
    const keys = {'schemaVersion', 'curriculumVersion', 'kind', 'itemId'};
    if (json.length != keys.length ||
        !json.keys.every(keys.contains) ||
        json['schemaVersion'] is! String ||
        json['schemaVersion'] != schemaVersion ||
        json['curriculumVersion'] is! String ||
        json['itemId'] is! String) {
      throw const FormatException('Unsupported curriculum reference record.');
    }
    final kind = CurriculumItemKind.values
        .where((value) => value.name == json['kind'])
        .firstOrNull;
    if (kind == null) {
      throw const FormatException('Unknown curriculum item kind.');
    }
    final reference = CurriculumItemReference(
      curriculumVersion: json['curriculumVersion']! as String,
      kind: kind,
      itemId: json['itemId']! as String,
    );
    reference.validate();
    return reference;
  }

  @override
  bool operator ==(Object other) =>
      other is CurriculumItemReference &&
      curriculumVersion == other.curriculumVersion &&
      kind == other.kind &&
      itemId == other.itemId;

  @override
  int get hashCode => Object.hash(curriculumVersion, kind, itemId);
}
