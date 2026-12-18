@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';

import 'support/sqlite_safety_contract.dart';

void main() => registerSqliteSafetyContract();
