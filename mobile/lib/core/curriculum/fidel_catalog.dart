/// Core Ethiopic glyph inventory. Structural and pronunciation claims require educator review.
final class FidelFamily {
  const FidelFamily(this.root);
  final int root;
  List<String> get orders => List.unmodifiable(
        List.generate(7, (index) => String.fromCharCode(root + index)),
      );
}

abstract final class FidelCatalog {
  static const roots = <int>[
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
  static final families =
      List<FidelFamily>.unmodifiable(roots.map(FidelFamily.new));
}
