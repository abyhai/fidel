import 'package:sqlite3/sqlite3.dart';

/// Connection-only safeguards. No migration, data rewrite or backup change.
/// These stable sqlite3_db_config IDs are documented at
/// https://www.sqlite.org/c3ref/c_dbconfig_defensive.html . The pinned Dart
/// wrapper exposes setIntConfig but does not name these three constants.
/// Unsupported native options throw; never silently reopen with weaker settings.
void configureSqliteSafety(Database database) {
  const enableLoadExtension = 1005;
  const defensive = 1010;
  const trustedSchema = 1017;
  database.config
    ..setIntConfig(defensive, 1)
    ..setIntConfig(trustedSchema, 0)
    ..doubleQuotedStringLiterals = false;
  // Some native builds omit extension support entirely. That is stronger than
  // disabling it at runtime; do not call an omitted db_config option. Any other
  // unsupported configuration still fails rather than being ignored.
  final omitted = database
          .select(
              "SELECT sqlite_compileoption_used('OMIT_LOAD_EXTENSION') AS omitted")
          .single['omitted'] ==
      1;
  if (!omitted) database.config.setIntConfig(enableLoadExtension, 0);
}
