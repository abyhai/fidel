import 'package:fidel_kids/core/localization/fidel_strings.dart';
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
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(amharic).message(key, args);
  final document = pw.Document(
      title: FidelStrings(amharic).message('worksheet.document_title'),
      author: const FidelStrings(false).message('brand.name'));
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
                pw.Text(tr('s_8a6360599e76'),
                    style: font.copyWith(fontSize: 22)),
                pw.SizedBox(height: 10),
                pw.Text(tr('s_548a00774bbb')),
                pw.SizedBox(height: 6),
                pw.Text(tr('s_65cf9ec3d699')),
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
                    FidelStrings(amharic).message('worksheet.footer', [
                      VersionedFidelCatalog.currentVersion,
                      VersionedFidelCatalog.familyId(root)
                    ]),
                    style: font.copyWith(fontSize: 8)),
              ]))));
  return document.save();
}
