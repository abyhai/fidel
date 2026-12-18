# Mobile foundation
Use Flutter 3.27.4 (Dart 3.6.2), matching CI. From mobile: `flutter pub get --enforce-lockfile`, `flutter analyze`, `flutter test`. The app lockfile is committed for reproducible dependency resolution.
The browser target uses IndexedDB database version 3 through the shared repository; native SQLite retains its filename at schema 4. Existing profiles, preferences and progress survive additive migrations. See [browser architecture, local launch and validation](../docs/browser-preview.md). The normal preview uses local profiles created through setup; the isolated smoke entry seeds synthetic test data only. Public deployment is not approved.
Native projects use approved `com.fidelkids.app` IDs and Fidel launcher/splash assets. `bash tool/bootstrap_native.sh` verifies committed wrappers and enforced dependencies without regenerating the app. Use `pod install --deployment` from `ios` on Mac with the genuine lock/integration. OS-managed backups under parent/device settings and 90-day detailed history followed by summaries are approved; current native checks include a third eligibility test. See [native evidence](../docs/native-configuration.md) and [privacy decisions](../docs/privacy-decisions.md).
Phase 03 introduces character-led first run and restores saved learner, language, companion, sound and reduced motion. Existing families choose their learner after migration. Interrupted rounds restart fresh with committed progress preserved. See [journey architecture and limitations](../docs/learning-journey.md).
The redesign includes original scenes/icons, bundled Nunito/Ethiopic fonts, retained tabs and refreshed child/parent screens. See [the review](../docs/premium-redesign.md). No application-operated learning sync service is introduced; OS backups follow device/account settings and have their own snapshot lifecycle. Durable evidence, 90-day detail pruning and summary retention are implemented through the [shared repository](../docs/durable-learning-evidence.md) and [game consumers](../docs/game-learning-evidence.md).

On Windows, SQLite unit/widget tests need a SQLite DLL on the process PATH. The local validation used a test-only copy of `C:/Windows/System32/winsqlite3.dll` named `sqlite3.dll` in the ignored repository `.tools/native/` directory. Add that directory to PATH for the test process. This does not replace native app plugin linkage or device validation.

To regenerate the design gallery screenshots, run `flutter test tool/capture_design_test.dart` from this directory. The helper loads the bundled fonts and captures the implemented UI into `design/previews/`.

Phase 09's [reading catalog and offline reader](../docs/reading-academy.md) preserve
the eight draft words and gate passages on text/art review. Regenerate its real-font
captures with `flutter test tool/capture_reading_test.dart`; no draft stories are
exposed and browsing is not assessed reading evidence.
