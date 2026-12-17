import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/curriculum/fidel_catalog.dart';

void main() {
  test('core inventory has 33 families and 231 unique glyphs', () {
    expect(FidelCatalog.families.length, 33);
    final glyphs = FidelCatalog.families.expand((f) => f.orders).toList();
    expect(glyphs.length, 231);
    expect(glyphs.toSet().length, 231);
    expect(glyphs.first, 'ሀ');
    expect(glyphs.last, 'ፆ');
  });
}
