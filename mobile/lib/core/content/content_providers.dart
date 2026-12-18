import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'content_repository.dart';
import 'content_storage.dart';

final contentStorageOpenerProvider =
    Provider<Future<ContentStorage> Function()>((ref) => openContentStorage);
final contentRepositoryProvider =
    FutureProvider<ContentRepository>((ref) async {
  var disposed = false;
  ContentRepository? repository;
  ref.onDispose(() {
    disposed = true;
    repository?.close();
  });
  final storage = await ref.watch(contentStorageOpenerProvider)();
  if (disposed) {
    storage.close();
    throw StateError('Content provider disposed');
  }
  return repository = ContentRepository(storage);
});
final contentSelectionProvider = FutureProvider<ContentSelection>(
    (ref) async => (await ref.watch(contentRepositoryProvider.future)).load());
