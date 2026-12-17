# Permanent native configuration

Phase 02 imports reviewed native projects from **Flutter 3.27.4**, revision `d8a9f9a52e5af486f80d932e838ee93861ffd863`, without replacing the application or tests. The development version is **0.3.0+2**. [Draft PR #25](https://github.com/abyhai/fidel/pull/25) contains the implementation. Initial Android and unsigned iOS builds pass; the reviewed Mac dependency integration, corrected native test and clean locked rerun remain required before completion.

## Identity, data and branding

The owner explicitly approved **`com.fidelkids.app`** for Android and iOS on 2026-12-17. Android namespace, application ID and Kotlin package match; all iOS Runner configurations use the approved ID, with `.RunnerTests` for test bundles. Display name: **Fidel Kids**. No signing team, provisioning profile, production key or store submission is included. Android release builds do not reuse debug signing.

The existing native repository still opens **`fidel_profiles.sqlite`**, schema **2**, in the same application-support location. This phase changes neither its tables nor its learning aggregates. The approved package ID has a separate OS sandbox from the ignored `com.fidelkids.fidel_kids` experiment; its installed data is left intact, without an automatic cross-application import. Browser IndexedDB remains separate.

Launcher icons and launch screens use the existing violet/sunshine `ፊ` mark and bundled Noto Sans Ethiopic font, with the app's `#F6FBFF` launch background. The [asset exporter](../mobile/tool/export_brand_assets_test.dart) produces 34 assets recorded with dimensions, opacity and SHA-256 in the [brand manifest](../mobile/tool/brand-assets.json). Web icons are byte-identical to Phase 01. Android includes five legacy densities, an adaptive foreground and static Android 12+ launch resources; iOS retains all 19 icon slots, with 15 distinct opaque RGB icon files, plus three launch-image scales. The 1024px iOS icon was decoded and visually inspected.

The exporter asserts every iOS icon pixel is opaque and writes RGB PNG without an alpha channel. It uses the already-locked `crypto` 3.0.8 as a direct development dependency for manifest hashes. `cupertino_icons` 1.0.8 supplies the pinned Flutter template's platform icon font; all app-owned custom icons and visual design remain unchanged.

Automatic native OS backup policy has been requested from the owner and remains **pending**. Do not treat template backup defaults as an approved privacy policy. Native release remains gated while this choice and the later privacy review are incomplete. Android's documented automatic backup default and device-transfer behavior require explicit review; iOS Application Support files also need an explicit backup choice. [Android backup documentation](https://developer.android.com/identity/data/autobackup), [Apple file-system guidance](https://developer.apple.com/documentation/foundation/using-the-file-system-effectively).

## Reviewed toolchain

| Component | Configuration and boundary |
| --- | --- |
| Flutter / Dart | 3.27.4 / 3.6.2; framework revision above, committed [Android/iOS/web metadata](../mobile/.metadata), bootstrap guard and CI. The declared Dart floor is 3.6.0, matching the locked resolution. |
| Android | Minimum API 21; compile/target API 35 and NDK 26.1.10909125 from the pinned Flutter SDK. Orientation remains unlocked and handled by Flutter. These are configuration floors, not physical-device certification. |
| Android build | Java 17, AGP 8.1.0, Kotlin 1.8.22, Gradle 8.3; Java/Kotlin bytecode target 1.8. The unrelated local experiment's upgraded Gradle/Kotlin settings are not imported. |
| Gradle launcher | Official 8.3 scripts/JAR and verified distribution checksum. The SDK-generated project contained an older launcher; the reviewed replacement keeps the same Gradle distribution while enforcing its checksum. See [provenance](../mobile/android/gradle/wrapper/PROVENANCE.md). |
| iOS | Minimum 12.0, Swift 5, phone portrait/landscape left/right, iPad all four orientations. |
| Mac CI | Selects Xcode 16.4, verifies CocoaPods 1.17.0 and records actual Ruby/macOS/SDK versions. The [macOS 15 runner image inventory](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md) lists this toolchain; actual run evidence remains the authority. |
| Native dependencies | Committed Flutter lockfile is enforced. The actual CocoaPods lock and portable project integration were captured on Mac, with lock SHA-256 `2919e9dc0be4964691491d7ae03fd80bd9baf67e7ef348cdc226caef3ebedad6`. CI requires the tracked lock and `pod install --deployment`; the local guard verifies the Podfile byte checksum, and Git pins both files to LF. A clean rerun must verify them. They were not invented on Windows. |

## Reproducible checkout and CI

From `mobile`, run `bash tool/bootstrap_native.sh` with Node 22+, the pinned Flutter SDK and platform build tools available. This verifies committed wrappers and the [native configuration checker](../tool/check-native-config.mjs), then resolves the enforced lockfile. It does **not** regenerate wrappers or copy a new app into the repository.

Normal validation includes:

```text
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
flutter build apk --debug
flutter build ios --simulator --debug --no-codesign
```

The iOS command needs macOS/Xcode. [Native CI](../.github/workflows/native-build.yml) builds committed projects, records actual source/tool versions and uploads short-lived debug/simulator artifacts. It also runs native identity/orientation declaration tests on an available iOS 18.5 iPhone simulator and records structured result JSON. The initial Mac run captured the real Podfile.lock and portable integration diff, failing the reproducibility gate before they were committed. The final workflow requires a tracked lock before installation and never silently resolves one. A subsequent clean, locked run must pass; the artifact-capture run is not phase completion.

The configuration checker rejects incorrect identifiers, missing/mismatched brand assets, wrong image dimensions, iOS icon alpha channels, a changed Gradle launcher/distribution checksum, private/generated native files, committed signing secrets and machine-specific paths. Its regression tests use isolated fixtures. This complements builds; it does not certify a store binary or device behavior.

Machine-generated files remain ignored: Android local properties/caches/builds/keys and iOS Pods, generated Flutter configuration, symlinks, ephemeral frameworks and user workspace data. Preserve the executable Git mode for `android/gradlew`. The CocoaPods lock and portable Xcode integration are reviewed source, not caches.

## Version and release policy

`mobile/pubspec.yaml` is the version source. Android maps its build number to `versionCode`, and iOS maps it to `CFBundleVersion`; platform display versions use its semantic version. Increment build numbers for new distributed candidates and retain the same approved application IDs. **0.3.0+2 is a development milestone**, without production signing or commercial-release approval.

Phase 02 resolves the remaining 23-file Dart formatting debt from the Phase 00 audit; the two other formerly unformatted files were already touched and formatted in Phase 01. Formatting retains the premium UI and learning behavior. Physical devices, accessibility, low-memory/lifecycle coverage, approved curriculum/audio, privacy/commercial review and store release remain later gates.

## Validation record

- Asset export: PASS, one Flutter rendering/export test; native icon decoded and inspected. Web icons unchanged.
- Native static checker: PASS on the candidate; eleven regression tests pass, including missing/nonportable CocoaPods locks and changed Podfile content.
- Analysis, enforced Flutter lockfile, 72-file non-writing formatting and all 70 Flutter regressions: PASS locally, including a final run with the corrected Dart floor. [Analysis](evidence/phase-02/analyze.txt), [format](evidence/phase-02/format.txt), [tests](evidence/phase-02/native-tests.txt). All 37 Node tests pass (12 planning, 13 web-offline, one server, eleven native configuration); [final Node output](evidence/phase-02/node-final.txt).
- Standard web release build and scope-safe finalizer: PASS, 39 cached assets including the platform icon font; the earlier missing-font warning is gone. Actual Chrome CanvasKit navigation plus isolated HTML refresh/offline/font checks pass; [runtime result](evidence/phase-02/chrome-smoke.json). The final Dart-floor run also passed all 31 Chrome IndexedDB cases. Exact-head CI reruns both browsers on the complete candidate. [Build](evidence/phase-02/production-build.txt), [browser cases](evidence/phase-02/browser-chrome-tests.txt).
- Initial [native CI](https://github.com/abyhai/fidel/actions/runs/50126506853) on PR head `84125d7` built Android debug and the unsigned iOS simulator app. Native identity passed; the orientation-declaration test failed because it used contextual bundle lookup for both device variants. The [compiled app plist](evidence/phase-02/compiled-ios-info-initial.json) independently confirms the expected phone/tablet declarations and device families. The test now reads the actual packaged plist and retains the exact expected sets, with an added device-family assertion; its rerun is pending.
- The genuine CocoaPods lock and two portable integration files were captured, hash-verified and imported. See [initial CI boundaries](evidence/phase-02/initial-native-ci.json). Final native tests, `pod --deployment` and clean-source rerun remain pending. Local Android has no required NDK installation; no global toolchain settings were changed to hide that gap. No unexecuted check is recorded as passed.
