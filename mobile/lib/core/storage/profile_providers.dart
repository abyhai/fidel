import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import '../profiles/child_profile.dart';
import 'profile_database.dart';

final profileRepositoryProvider = FutureProvider<SqliteProfileRepository>((ref) async {
  var disposed = false;
  SqliteProfileRepository? repository;
  ref.onDispose(() {
    disposed = true;
    repository?.close();
  });
  final directory = await getApplicationSupportDirectory();
  if (disposed) throw StateError('Storage provider disposed');
  final db = sqlite3.open(p.join(directory.path, 'fidel_profiles.sqlite'));
  try {
    final opened = SqliteProfileRepository(db);
    repository = opened;
    return opened;
  } catch (_) {
    db.dispose();
    rethrow;
  }
});

final childProfilesProvider = FutureProvider<List<ChildProfile>>((ref) async {
  final repository = await ref.watch(profileRepositoryProvider.future);
  return repository.load();
});
