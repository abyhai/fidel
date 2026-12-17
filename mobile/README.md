# Mobile foundation
Use Flutter 3.27.4 (Dart 3.6.2), matching CI. From mobile: `flutter pub get`, `flutter analyze`, `flutter test`. The app lockfile is committed for reproducible dependency resolution.
Platform wrappers are not yet committed. Generate in a clean temporary Flutter project using --org com.fidelkids --project-name fidel_kids --platforms android,ios, then review and import wrappers without replacing lib or test. Bundle identifier is provisional.
The implemented redesign includes shared visual tokens, original vector scenes and icons, bundled Nunito/Noto Sans Ethiopic typography, retained tab sessions, and refreshed child and parent screens. See [the review and roadmap](../docs/premium-redesign.md) for delivered scope and remaining work. No analytics or network services are used by the app.

On Windows, SQLite unit/widget tests need a SQLite DLL on the process PATH. The local validation used a test-only copy of `C:/Windows/System32/winsqlite3.dll` named `sqlite3.dll` in the ignored repository `.tools/native/` directory. Add that directory to PATH for the test process. This does not replace native app plugin linkage or device validation.

To regenerate the design gallery screenshots, run `flutter test tool/capture_design_test.dart` from this directory. The helper loads the bundled fonts and captures the implemented UI into `design/previews/`.
