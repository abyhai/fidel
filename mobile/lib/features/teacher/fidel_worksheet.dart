import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../core/curriculum/fidel_catalog.dart';
import '../../core/curriculum/versioned_fidel_catalog.dart';

/// Original look-and-copy sheet; no pronunciation, tracing or stroke-order claim.
/// Every sheet labels the inherited inventory's actual draft review status.
Future<Uint8List> buildFidelWorksheet(
    {required int root, required bool amharic}) async {
  if (!FidelCatalog.roots.contains(root)) {
    throw const FormatException('Unknown family');
  }
  final latin = pw.Font.ttf(await rootBundle.load('assets/fonts/Nunito.ttf'));
  final ethiopic =
      pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSansEthiopic.ttf'));
  final font = pw.TextStyle(
      font: latin,
      fontFallback: [ethiopic],
      fontSize: 11,
      color: const PdfColor.fromInt(0xff29344f));
  String tr(String en, String am) => amharic ? am : en;
  final document = pw.Document(
      title: 'Fidel Kids - draft visual copy reference', author: 'Fidel Kids');
  final glyphs = FidelFamily(root).orders;
  document.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      theme: pw.ThemeData.withFont(base: latin, fontFallback: [ethiopic]),
      build: (context) => pw.DefaultTextStyle(
          style: font,
          child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(tr('Fidel - look and copy', 'ፊደል - ተመልከትና ቅዳ'),
                    style: font.copyWith(fontSize: 22)),
                pw.SizedBox(height: 10),
                pw.Text(tr(
                    'Draft reference - educator review pending. Use with a grown-up.',
                    'ረቂቅ ማጣቀሻ - የአስተማሪ ግምገማ ይጠብቃል። ከአዋቂ ጋር ይጠቀሙ።')),
                pw.SizedBox(height: 6),
                pw.Text(tr(
                    'Look at each shown letter. Copy it in the empty boxes if you wish. This sheet does not teach stroke order or assess reading.',
                    'እያንዳንዱን ፊደል ተመልከት። ከፈለግህ በባዶ ሳጥኖቹ ቅዳ። ይህ ወረቀት የአጻጻፍ ቅደም ተከተልን አያስተምርም፤ ንባብንም አይገመግምም።')),
                pw.SizedBox(height: 18),
                for (final glyph in glyphs)
                  pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 10),
                      child: pw.Row(children: [
                        pw.Container(
                            width: 62,
                            height: 66,
                            alignment: pw.Alignment.center,
                            decoration: pw.BoxDecoration(
                                color: const PdfColor.fromInt(0xffe9dfff),
                                borderRadius: pw.BorderRadius.circular(8)),
                            child: pw.Text(glyph,
                                style: pw.TextStyle(
                                    font: ethiopic, fontSize: 36))),
                        pw.SizedBox(width: 14),
                        for (var i = 0; i < 5; i++)
                          pw.Padding(
                              padding: const pw.EdgeInsets.only(right: 8),
                              child: pw.Container(
                                  width: 66,
                                  height: 66,
                                  decoration: pw.BoxDecoration(
                                      border: pw.Border.all(
                                          color: const PdfColor.fromInt(
                                              0xff52627b),
                                          width: 0.7),
                                      borderRadius:
                                          pw.BorderRadius.circular(6)))),
                      ])),
                pw.Spacer(),
                pw.Text(
                    'Fidel Kids | ${VersionedFidelCatalog.currentVersion} | ${VersionedFidelCatalog.familyId(root)} | DRAFT',
                    style: font.copyWith(fontSize: 8)),
              ]))));
  return document.save();
}
