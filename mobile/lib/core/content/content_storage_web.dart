import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'content_repository.dart';

Future<ContentStorage> openContentStorage() => IndexedDbContentStorage.open();

final class IndexedDbContentStorage implements ContentStorage {
  IndexedDbContentStorage._(this.database) {
    database.onversionchange = ((web.Event _) => close()).toJS;
  }
  final web.IDBDatabase database;
  bool closed = false;
  static Future<IndexedDbContentStorage> open(
      {String name = 'fidel_kids_content_v1'}) async {
    if (web.window.indexedDB.isUndefinedOrNull) {
      throw StateError('Content storage unavailable');
    }
    final result = Completer<IndexedDbContentStorage>();
    final request = web.window.indexedDB.open(name, 1);
    var abandoned = false;
    final timer = Timer(const Duration(seconds: 10), () {
      abandoned = true;
      if (!result.isCompleted) {
        result.completeError(StateError('Content storage open timed out'));
      }
    });
    request.onupgradeneeded = ((web.Event _) {
      (request.result as web.IDBDatabase).createObjectStore('state');
    }).toJS;
    request.onsuccess = ((web.Event _) {
      timer.cancel();
      final db = request.result as web.IDBDatabase;
      if (abandoned) {
        db.close();
        return;
      }
      result.complete(IndexedDbContentStorage._(db));
    }).toJS;
    request.onerror = ((web.Event _) {
      timer.cancel();
      if (!result.isCompleted) {
        result.completeError(StateError('Content storage open failed'));
      }
    }).toJS;
    return result.future;
  }

  Future<String?> _transaction(String Function(String?)? change) {
    if (closed) return Future.error(StateError('Content storage closed'));
    final done = Completer<String?>();
    final tx = database.transaction(
        'state'.toJS, change == null ? 'readonly' : 'readwrite');
    final store = tx.objectStore('state');
    final get = store.get(1.toJS);
    String? value;
    Object? failure;
    tx.oncomplete = ((web.Event _) => done.complete(value)).toJS;
    tx.onabort = ((web.Event _) => done.completeError(
        failure ?? StateError('Content transaction aborted'))).toJS;
    get.onsuccess = ((web.Event _) {
      try {
        final raw = get.result;
        if (!raw.isUndefinedOrNull && !raw.typeofEquals('string')) {
          throw StateError('Invalid content storage value');
        }
        value = raw.isUndefinedOrNull ? null : (raw as JSString).toDart;
        if (change != null) store.put(change(value).toJS, 1.toJS);
      } catch (error) {
        failure = error;
        tx.abort();
      }
    }).toJS;
    return done.future;
  }

  @override
  Future<String?> read() => _transaction(null);
  @override
  Future<void> update(String Function(String?) change) async {
    await _transaction(change);
  }

  @override
  void close() {
    if (!closed) {
      closed = true;
      database.close();
    }
  }
}
