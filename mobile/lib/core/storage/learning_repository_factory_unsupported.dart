import '../profiles/learning_repository.dart';

Future<LearningRepository> openLearningRepository() async =>
    throw UnsupportedError(
        'Durable learning storage is unavailable on this platform.');
