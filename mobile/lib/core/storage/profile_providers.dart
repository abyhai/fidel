import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../profiles/child_profile.dart';
import '../profiles/learning_repository.dart';
import 'learning_repository_factory.dart';

final learningRepositoryOpenerProvider =
    Provider<Future<LearningRepository> Function()>(
        (ref) => openLearningRepository);

final profileRepositoryProvider =
    FutureProvider<LearningRepository>((ref) async {
  var disposed = false;
  LearningRepository? repository;
  ref.onDispose(() {
    disposed = true;
    repository?.close();
  });
  final opened = await ref.watch(learningRepositoryOpenerProvider)();
  if (disposed) {
    opened.close();
    throw StateError('Storage provider disposed');
  }
  repository = opened;
  return opened;
});

final childProfilesProvider = FutureProvider<List<ChildProfile>>((ref) async {
  final repository = await ref.watch(profileRepositoryProvider.future);
  return repository.load();
});
