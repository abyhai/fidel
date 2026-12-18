import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import 'local_document_export.dart';

Future<DocumentExportResult> exportDocument(
    String filename, String mime, Uint8List bytes) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  try {
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = filename;
    web.document.body!.append(anchor);
    anchor.click();
    anchor.remove();
    // Browser downloads are requested, not proof that the user kept the file.
    return DocumentExportResult.exported;
  } finally {
    Future<void>.delayed(
        const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  }
}
