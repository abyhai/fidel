import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import '../profiles/learning_repository.dart';
import 'profile_database.dart';

Future<LearningRepository> openLearningRepository() async {
  final directory = await getApplicationSupportDirectory();
  // Preserve the existing native filename and schema/data migration behavior.
  final database =
      sqlite3.open(p.join(directory.path, 'fidel_profiles.sqlite'));
  try {
    return SqliteProfileRepository(database);
  } catch (_) {
    database.dispose();
    rethrow;
  }
}
