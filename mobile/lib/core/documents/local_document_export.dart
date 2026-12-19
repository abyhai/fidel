import 'dart:typed_data';
import 'local_document_export_native.dart'
    if (dart.library.js_interop) 'local_document_export_web.dart' as platform;

enum DocumentExportResult { exported, cancelled, unavailable }

/// Explicit adult action only; no network upload, arbitrary path or storage permission.
Future<DocumentExportResult> exportLocalDocument(
    String filename, String mime, Uint8List bytes) {
  if (!RegExp(r'^fidel-[a-z0-9-]{1,60}\.(pdf|json)$').hasMatch(filename) ||
      !{'application/pdf', 'application/json'}.contains(mime) ||
      bytes.isEmpty ||
      bytes.length > 8 * 1024 * 1024) {
    throw const FormatException('Invalid local document');
  }
  return platform.exportDocument(filename, mime, bytes);
}
