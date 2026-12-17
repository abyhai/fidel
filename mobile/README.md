# Mobile foundation
Run with Flutter 3.24 or later (Dart 3.5+). From mobile: flutter pub get, dart format lib test, flutter analyze, flutter test.
Platform wrappers are not yet committed. Generate in a clean temporary Flutter project using --org com.fidelkids --project-name fidel_kids --platforms android,ios, then review and import wrappers without replacing lib or test. Bundle identifier is provisional.
This minimal library shell is not the approved premium UI. Fonts, assets, routing, offline persistence, localization review and device builds remain outstanding. No analytics or network services.
