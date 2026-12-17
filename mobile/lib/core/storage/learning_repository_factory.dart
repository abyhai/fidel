import '../profiles/learning_repository.dart';
import 'learning_repository_factory_unsupported.dart'
    if (dart.library.io) 'learning_repository_factory_native.dart'
    if (dart.library.html) 'learning_repository_factory_web.dart' as platform;

/// The native and browser imports stay behind this platform boundary.
Future<LearningRepository> openLearningRepository() =>
    platform.openLearningRepository();
