import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const glyph = CurriculumItemReference(
    curriculumVersion: 'fidel-core-1',
    kind: CurriculumItemKind.glyph,
    itemId: 'fidel.glyph.u1200',
  );

  test('reference roundtrip retains snapshot, kind and stable identity', () {
    final decoded = CurriculumItemReference.fromJson(glyph.toJson());
    expect(decoded, glyph);
    expect(decoded.hashCode, glyph.hashCode);
    expect({glyph, decoded}, hasLength(1));
    expect(decoded.toJson(), {
      'schemaVersion': '1',
      'curriculumVersion': 'fidel-core-1',
      'kind': 'glyph',
      'itemId': 'fidel.glyph.u1200',
    });
    expect(
      const CurriculumItemReference(
        curriculumVersion: 'fidel-core-2',
        kind: CurriculumItemKind.glyph,
        itemId: 'fidel.glyph.u1200',
      ),
      isNot(glyph),
    );
  });

  test('all three kinds decode with their own ID namespace', () {
    for (final (kind, id) in [
      (CurriculumItemKind.family, 'fidel.family.u1200'),
      (CurriculumItemKind.glyph, 'fidel.glyph.u1356'),
      (CurriculumItemKind.order, 'fidel.order.7'),
    ]) {
      final reference = CurriculumItemReference(
        curriculumVersion: 'fidel-core-1',
        kind: kind,
        itemId: id,
      );
      expect(CurriculumItemReference.fromJson(reference.toJson()), reference);
    }
  });

  test('malformed or future serialized records are rejected', () {
    final valid = glyph.toJson();
    final invalid = <Map<String, Object?>>[
      {...valid, 'schemaVersion': '2'},
      {...valid, 'schemaVersion': '01'},
      {...valid, 'schemaVersion': 1},
      {...valid, 'schemaVersion': 1.0},
      {...valid, 'schemaVersion': true},
      {...valid, 'schemaVersion': null},
      {...valid, 'extra': true},
      {...valid}..remove('curriculumVersion'),
      {...valid, 'kind': 'word'},
      {...valid, 'kind': 0},
      {...valid, 'itemId': null},
      {...valid, 'curriculumVersion': ''},
      {...valid, 'curriculumVersion': 'Fidel core 1'},
      {...valid, 'curriculumVersion': ' fidel-core-1'},
      {...valid, 'itemId': 'fidel.family.u1200'},
      {...valid, 'itemId': 'fidel.glyph.u12A0'},
      {...valid, 'itemId': 'fidel.glyph.u01200'},
      {...valid, 'itemId': 'fidel.glyph.u110000'},
      {...valid, 'itemId': 'fidel.glyph.ud800'},
      {...valid, 'kind': 'order', 'itemId': 'fidel.order.0'},
      {...valid, 'kind': 'order', 'itemId': 'fidel.order.8'},
    ];
    for (final record in invalid) {
      expect(
          () => CurriculumItemReference.fromJson(record), throwsFormatException,
          reason: '$record');
    }
  });

  test('invalid const references fail before encoding', () {
    const malformed = CurriculumItemReference(
      curriculumVersion: 'fidel-core-1',
      kind: CurriculumItemKind.glyph,
      itemId: 'fidel.order.1',
    );
    expect(malformed.validate, throwsFormatException);
    expect(malformed.toJson, throwsFormatException);
  });
}
