# Permanent native configuration

Phase 02 merged through [PR #25](https://github.com/abyhai/fidel/pull/25), commit `a5ee68b3ce2b917cf6c5fa8046a80eb97f1db783`, after six checks passed on `27a129c9e977ce11c86da2644af2effa20564bbe`. Permanent projects use **Flutter 3.27.4**, revision `d8a9f9a52e5af486f80d932e838ee93861ffd863`, and development version **0.3.0+2**. Builds, locked integration and **3/3 hosted iOS tests**, including backup eligibility, pass. [Final CI](evidence/phase-02/approved-final/ci-checks.json), [actual native summary](evidence/phase-02/approved-final/ios-test-summary.json). Commercial release remains separate.

## Identity, data and branding

The owner explicitly approved **`com.fidelkids.app`** for Android and iOS on 2026-12-17. Android namespace, application ID and Kotlin package match; all iOS Runner configurations use the approved ID, with `.RunnerTests` for test bundles. Display name: **Fidel Kids**. No signing team, provisioning profile, production key or store submission is included. Android release builds do not reuse debug signing.

The Phase 02 baseline retains **`fidel_profiles.sqlite`**, schema **2**, in the same application-support location without changing its tables/aggregates. Phase 03 separately adds the documented schema-3 preferences migration. The approved package ID has a separate sandbox from the ignored `com.fidelkids.fidel_kids` experiment; its data is left intact without automatic import. Browser IndexedDB remains separate.

Launcher icons and launch screens use the existing violet/sunshine `ፊ` mark and bundled Noto Sans Ethiopic font, with the app's `#F6FBFF` launch background. The [asset exporter](../mobile/tool/export_brand_assets_test.dart) produces 34 assets recorded with dimensions, opacity and SHA-256 in the [brand manifest](../mobile/tool/brand-assets.json). Web icons are byte-identical to Phase 01. Android includes five legacy densities, an adaptive foreground and static Android 12+ launch resources; iOS retains all 19 icon slots, with 15 distinct opaque RGB icon files, plus three launch-image scales. The 1024px iOS icon was decoded and visually inspected.

The exporter asserts every iOS icon pixel is opaque and writes RGB PNG without an alpha channel. It uses the already-locked `crypto` 3.0.8 as a direct development dependency for manifest hashes. `cupertino_icons` 1.0.8 supplies the pinned Flutter template's platform icon font; all app-owned custom icons and visual design remain unchanged.

The owner approved **OS-managed backups under parent/device settings** on 2026-12-17; see the [decision record](privacy-decisions.md). Android explicitly sets `allowBackup="true"`, with no custom backup agent/extraction overrides. iOS Application Support retains its normal eligibility, with no exclusion flag writes. The native guard and hosted iOS eligibility test verify these declarations/location. Actual backup/restore, scheduling, quotas and old snapshots remain OS-controlled and require physical-device evidence. The application's approved 90-day detail policy cannot erase existing system snapshots. [Android backup documentation](https://developer.android.com/identity/data/autobackup), [Apple file-system guidance](https://developer.apple.com/documentation/foundation/using-the-file-system-effectively).

## Reviewed toolchain

| Component | Configuration and boundary |
| --- | --- |
| Flutter / Dart | 3.27.4 / 3.6.2; framework revision above, committed [Android/iOS/web metadata](../mobile/.metadata), bootstrap guard and CI. The declared Dart floor is 3.6.0, matching the locked resolution. |
| Android | Minimum API 21; compile/target API 35 and NDK 26.1.10909125 from the pinned Flutter SDK. Orientation remains unlocked and handled by Flutter. These are configuration floors, not physical-device certification. |
| Android build | Java 17, AGP 8.1.0, Kotlin 1.8.22, Gradle 8.3; Java/Kotlin bytecode target 1.8. The unrelated local experiment's upgraded Gradle/Kotlin settings are not imported. |
| Gradle launcher | Official 8.3 scripts/JAR and verified distribution checksum. The SDK-generated project contained an older launcher; the reviewed replacement keeps the same Gradle distribution while enforcing its checksum. See [provenance](../mobile/android/gradle/wrapper/PROVENANCE.md). |
| iOS | Minimum 12.0, Swift 5, phone portrait/landscape left/right, iPad all four orientations. |
| Mac CI | Selects Xcode 16.4, verifies CocoaPods 1.17.0 and records actual Ruby/macOS/SDK versions. The [macOS 15 runner image inventory](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md) lists this toolchain; actual run evidence remains the authority. |
| Native dependencies | Committed Flutter lockfile is enforced. The actual CocoaPods lock and portable project integration were captured on Mac, with lock SHA-256 `2919e9dc0be4964691491d7ae03fd80bd9baf67e7ef348cdc226caef3ebedad6`. CI requires the tracked lock and `pod install --deployment`; the local guard verifies the Podfile byte checksum, and Git pins both files to LF. The clean locked CI rerun passed. They were not invented on Windows. |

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

The iOS command needs macOS/Xcode. [Native CI](../.github/workflows/native-build.yml) builds committed projects, records actual source/tool versions and uploads short-lived debug/simulator artifacts. It also runs native identity/orientation declaration tests on an available iOS 18.5 iPhone simulator and records structured result JSON. The initial Mac run captured the real Podfile.lock and portable integration diff, failing the reproducibility gate before they were committed. The final workflow requires a tracked lock before installation and never silently resolves one. The subsequent clean, locked run passed; the initial artifact-capture run remains documented separately.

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
- Initial [native CI](https://github.com/abyhai/fidel/actions/runs/50126506853) on PR head `84125d7` built Android debug and the unsigned iOS simulator app. Native identity passed; the orientation-declaration test failed because it used contextual bundle lookup for both device variants. The [compiled app plist](evidence/phase-02/compiled-ios-info-initial.json) independently confirms the expected phone/tablet declarations and device families. The corrected test reads the actual packaged plist and retains the exact expected sets, with an added device-family assertion.
- All six [exact-head checks](evidence/phase-02/final-ci.json) pass on `04ac73d44d825e2772069c30a5f8078c723a5863`: [Android and iOS](https://github.com/abyhai/fidel/actions/runs/50131047868), [Chrome and Edge](https://github.com/abyhai/fidel/actions/runs/50131047654), [Flutter](https://github.com/abyhai/fidel/actions/runs/50131047565) and [planning](https://github.com/abyhai/fidel/actions/runs/50131047675). The Mac job passed deployment-only dependency installation, unsigned simulator build, **2/2 native metadata tests** on iPhone 16 Pro / iOS 18.5 and the clean-source gate. The actual [xcresult summary](evidence/phase-02/ios-native-test-summary.json) is retained.
- Approved-backup guard regressions: **13/13 PASS**, including disabled/absent/misplaced/duplicate/comment-only attributes and custom backup overrides. The hosted Application Support eligibility test passed on Mac alongside unchanged identity/orientation assertions: **3/3 PASS**. Eligibility is not a physical backup/restore result.
- Reconciled approved-policy checkpoint `51422e157bfe53258d10b42ab3c6136ca1d28d72`: offline enforced lock, analysis, all **84 Dart files** formatted, **113 native tests**, **39 Node tests** and the 75-file native guard pass. [Local results](evidence/phase-02/approved-final/results.json), [tests](evidence/phase-02/approved-final/native-tests.txt), [Node](evidence/phase-02/approved-final/node-tests.txt), [format](evidence/phase-02/approved-final/format.txt). All six subsequent exact-head CI jobs passed and PR #25 merged.
- The genuine CocoaPods lock and two portable integration files were captured, hash-verified and imported; [initial CI boundaries](evidence/phase-02/initial-native-ci.json) remain available. Local Android has no required NDK installation; native build evidence comes from CI. No global toolchain settings were changed. Physical devices, production signing and later privacy/release review remain pending; backup and 90-day history choices are approved.
