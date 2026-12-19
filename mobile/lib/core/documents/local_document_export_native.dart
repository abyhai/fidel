import 'package:flutter/services.dart';
import 'local_document_export.dart';

Future<DocumentExportResult> exportDocument(
    String filename, String mime, Uint8List bytes) async {
  try {
    final result = await const MethodChannel('fidelkids/local_documents')
        .invokeMethod<String>('export', {
      'filename': filename,
      'mime': mime,
      'bytes': bytes,
    });
    return switch (result) {
      'exported' => DocumentExportResult.exported,
      'cancelled' => DocumentExportResult.cancelled,
      _ => DocumentExportResult.unavailable
    };
  } on MissingPluginException {
    return DocumentExportResult.unavailable;
  }
}
