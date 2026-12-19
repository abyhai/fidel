import 'package:flutter_test/flutter_test.dart';
import 'learning_repository_contract.dart' show ContractTestRegistrar;
import 'package:sqlite3/sqlite3.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/content/content_storage_native.dart';

void registerSqliteSafetyContract({ContractTestRegistrar? testRegistrar}) {
  final ContractTestRegistrar testCase = testRegistrar ??
      (description, body, {skip}) => test(description, body, skip: skip);
  for (final learning in [true, false]) {
    group(learning ? 'Learning SQLite safety' : 'Content SQLite safety', () {
      late Database database;
      late void Function() close;
      setUp(() {
        database = sqlite3.openInMemory();
        close = learning
            ? SqliteProfileRepository(database).close
            : SqliteContentStorage(database).close;
      });
      tearDown(() => close());
      testCase(
          'extension loading and accidental string-literal identifiers are disabled',
          () {
        expect(
            database.select('PRAGMA trusted_schema').single['trusted_schema'],
            0);
        final omitted = database
                .select(
                    "SELECT sqlite_compileoption_used('OMIT_LOAD_EXTENSION') AS omitted")
                .single['omitted'] ==
            1;
        expect(
            () => database
                .select("SELECT load_extension('nonexistent-test-extension')"),
            throwsA(isA<SqliteException>().having(
                (e) => e.message,
                'extension rejection',
                contains(omitted ? 'no such function' : 'not authorized'))));
        expect(() => database.select('SELECT "not_a_column"'),
            throwsA(isA<SqliteException>()));
        expect(database.select("SELECT 'literal' AS value").single['value'],
            'literal');
      });
      testCase(
          'defensive mode blocks direct schema corruption and preserves existing values',
          () {
        database.execute('CREATE TABLE protected (value TEXT)');
        database.execute('INSERT INTO protected VALUES (?)', ['ሀ existing']);
        database.execute('PRAGMA writable_schema=ON');
        expect(
            () => database
                .execute("DELETE FROM sqlite_master WHERE name='protected'"),
            throwsA(isA<SqliteException>()));
        expect(database.select('SELECT value FROM protected').single['value'],
            'ሀ existing');
        expect(database.select('PRAGMA user_version').single['user_version'],
            learning ? 4 : 1);
      });
      testCase('untrusted schema cannot invoke an application-defined function',
          () {
        var calls = 0;
        database.createFunction(
            functionName: 'test_sensitive',
            directOnly: false,
            argumentCount: const AllowedArgumentCount(0),
            function: (_) {
              calls++;
              return 7;
            });
        database.execute(
            'CREATE VIEW dangerous_schema AS SELECT test_sensitive() AS value');
        expect(() => database.select('SELECT value FROM dangerous_schema'),
            throwsA(isA<SqliteException>()));
        expect(calls, 0);
        expect(
            database.select('SELECT test_sensitive() AS value').single['value'],
            7);
        expect(calls, 1);
      });
    });
  }
}
