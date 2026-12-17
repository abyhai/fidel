import '../profiles/learning_repository.dart';
import 'indexeddb_learning_repository.dart';

Future<LearningRepository> openLearningRepository() =>
    IndexedDbLearningRepository.open();
