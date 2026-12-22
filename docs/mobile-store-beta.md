# Fidel Kids — private mobile store beta

**Status: engineering preparation, not signed, uploaded, or approved for
public distribution.** This plan preserves the approved package/bundle ID
`com.fidelkids.app`, all learning data, the mobile-first experience, existing
native integration suites and all [release gates](release-readiness.md).

## 1. Candidate and evidence

Use the latest reviewed Home/Kitchen candidate (PR #74, stacked on PR #73).
The 2026-12-22 review retrieved artifacts from
[Native build validation run 50672021618](https://github.com/abyhai/fidel/actions/runs/50672021618).
The actual CI checkout recorded in those artifacts is
`97390848dbffb7d45d4d583008b162ee280ad284`; the PR #74 head was
`d9f369004b721997b5309acdac526863514cda3c`. These are **prior candidate**
results, not validation of the new preparation commit.

| Artifact | Observed evidence | Use |
| --- | --- | --- |
| [Android CI bundle](https://github.com/abyhai/fidel/actions/runs/50672021618/artifacts/17383843981) | Debug APK, 0.3.0+2, API 21 minimum/API 36 target; SHA-256 `c34dd21b5f755542952ef8ff3bda61ec27222ea5a7799d0280b5f81992138ab7` | Install for supervised Android device testing, not a store submission |
| Same Android CI bundle, unsigned release AAB | SHA-256 `63255ce805b4e6ec85b89ddf9590d82686bba33f99eb332cc045658d5908d60a`; observed 64-bit ELF load segments align at 16 KiB, no JAR signature entries | Review only; not a signed Play deliverable. Bundle-generated APK ZIP alignment and actual 16 KiB devices still need validation |
| [iOS CI bundle](https://github.com/abyhai/fidel/actions/runs/50672021618/artifacts/17479697390) | Xcode 26.3, SDK 26.2, iPhone/iPad device families, unsigned release device app; iOS 12.0 package minimum in this older artifact | Review only; neither an installable TestFlight IPA nor evidence of actual iOS 12 support |

Artifacts expire; regenerate from the accepted exact release commit. CI for
this change must verify the new iOS 13.0 minimum in the actual device bundle,
both app device families, CocoaPods deployment resolution without lock
drift, Android unsigned bundle and the existing integration suites. Added
iPad simulator coverage is independent of the iPhone job. The prior iOS
integration run on main hit a VM-service startup timeout; PR #74's newer run
passed after rerun. Preserve real failure semantics and logs. A simulator
pass does not replace physical device acceptance.

## 2. Candidate baseline and private rollout

- Agree which pending design PRs are accepted. Merge only in dependency
  order and only after exact-head CI and normal branch protection.
- Rebuild the accepted exact SHA; preserve app identity and existing
  profile database. Never change the bundle identifier solely to make a
  store upload work.
- Keep Flutter 3.27.4, pinned Gradle/AGP/Kotlin, CocoaPods 1.17.0 and Xcode
  26.3 for the current review. The minimum deployment floor is raised to
  iOS/iPadOS 13.0 in the Xcode project, Framework plist and Podfile, with the
  Podfile checksum updated. iOS 12 devices are excluded. No claim of tested
  iOS 13 physical support is made; verify oldest supported hardware.
- The development version currently reads 0.3.0+2. The owner must check
  previously uploaded versions/build numbers in both consoles and choose
  unused, increasing build numbers. Record the exact source SHA, identifier,
  version/build, store processed build, signing certificate fingerprint,
  SHA-256 and test result (never commit credentials or private keys).
- Start with adults/parents and authorized internal testers, using demo data
  rather than real children's information until the privacy and consent
  requirements have been reviewed. No live purchase, subscriptions, public
  release, or production distribution is authorized by this plan.

## 3. Android — immediate local test and Play Internal Testing

For direct supervised debug testing, retrieve the APK from the reviewed job
above. Verify SHA-256, install from a trusted source, and disable the
temporary installation permission after installing. A developer with Android
platform-tools can use `adb install path/to/app-debug.apk` on a connected
test device. If Android reports an incompatible signature, **stop**. Use
a spare device or fresh test profile; do not uninstall/clear existing learner
data to work around a signature mismatch. Save and validate a backup first.
Store-distributed apps may use a different app-signing key from the debug APK.

For an internal Play track:

1. Owner verifies their Play Console account, organization/personal account
   type, app record, package ID and Play App Signing status. Reuse the approved
   existing upload key if the application already exists. Only the account
   owner should authorize enrollment/legal declarations, fees, key rotation
   or any production submission.
2. On a trusted development computer with the pinned SDK/toolchain, create
   an upload key only if there is no existing key. Use the official
   [Play signing guide](https://developer.android.com/studio/publish/app-signing)
   and [Flutter Android release instructions](https://docs.flutter.dev/deployment/android).
   Keep the key outside the checkout, securely backed up, with a strong
   password. Keytool prompts interactively; never put passwords in shell
   history, chat, repository, CI logs or artifacts.
3. Create the **ignored, local, access-restricted** `mobile/android/key.properties` file with
   these four property names. Values are placeholders, not real credentials.
   Use an absolute keystore path (forward slashes on Windows) or a path
   relative to `mobile/android`. Java properties escaping applies.

   ```properties
   storeFile=REPLACE_WITH_PRIVATE_KEYSTORE_PATH
   storePassword=REPLACE_LOCALLY
   keyAlias=REPLACE_LOCALLY
   keyPassword=REPLACE_LOCALLY
   ```

   Gradle fails for incomplete properties or a missing keystore. With no
   file, normal CI keeps release signing unconfigured and verifies its AAB
   is unsigned. It never falls back to a debug release signature. Confirm
   the credential file and keystore remain ignored; verify no secret is in
   the diff. On the trusted local computer, from `mobile/`, run:

   ```sh
   flutter pub get --enforce-lockfile
   flutter build appbundle --release --build-number N
   jarsigner -verify -verbose -certs build/app/outputs/bundle/release/app-release.aab
   ```

   Replace N with the unused approved integer. Verify the intended upload
   certificate fingerprint against Play Console and validate the bundle with
   the official bundletool. The signed local path still requires an actual
   credentialed build and signature check—unsigned CI cannot prove that.
4. Inspect final manifest, SDK levels, generated APK 16 KiB ZIP/ELF alignment,
   app permissions, intended audience and child-directed privacy/data-safety
   declarations against the actual binary. Complete only reviewed answers.
5. Upload the signed AAB to **Internal testing**, not Production. Add the
   authorized tester list, install from the opt-in Play link, capture console
   acceptance and verify upgrades/restarts/data retention. Internal testing
   supports up to 100 testers. New personal accounts subject to Google's
   production-access requirement must separately complete its applicable
   closed-test process; internal testing is not that production qualification.

References: [Play target API](https://support.google.com/googleplay/android-developer/answer/11926878),
[Google internal/closed testing](https://support.google.com/googleplay/android-developer/answer/9845334),
[personal account testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465),
[16 KiB page sizes](https://developer.android.com/guide/practices/page-sizes),
[Families policy](https://support.google.com/googleplay/android-developer/answer/9893335).

## 4. Apple — iPhone and iPad through TestFlight

1. Owner verifies paid Apple Developer Program membership/team and App Store
   Connect access; confirm app record and explicit bundle ID
   `com.fidelkids.app`. No team ID, distribution certificate, profile,
   private key or API key is assumed. The owner completes agreements and
   any identity/organization verification.
2. On a trusted Mac or approved protected macOS signing environment, select
   the owner team in Xcode (Runner workspace; Release configuration) and
   configure distribution signing. Verify the provisioning profile and
   entitlements for the actual app. Do not commit team IDs/certificate material
   or signing overrides. Owner-approved signing using a protected
   release environment can be designed after accounts and roles are verified;
   normal PR CI must not receive signing secrets.
3. In the accepted checkout, use pinned Flutter/Xcode/CocoaPods and the reviewed
   lock, then run from `mobile/`:

   ```sh
   flutter pub get --enforce-lockfile
   (cd ios && pod install --deployment)
   flutter build ipa --release --build-number N
   ```

   Replace N with the approved unused build number. Validate the signed
   archive in Xcode Organizer, including actual SDK/deployment floor,
   identifiers, signing, entitlements, iPhone/iPad support and privacy report.
   CI's unsigned device tar is **not** a TestFlight IPA. Use the official
   [Flutter iOS deployment guide](https://docs.flutter.dev/deployment/ios).
4. Resolve App Store Connect validation errors, export-compliance and privacy
   questions with the owner; do not guess answers. The prior unsigned
   release-app inventory showed Flutter and path_provider_foundation privacy
   manifests, but no app-root manifest. Review every required-reason API
   (app/native/SDK code), third-party SDK manifests/signatures and actual data
   flow; add accurate app declarations only where justified. Generate an
   Xcode privacy report for the final archive; inventory is not certification.
5. Upload to App Store Connect for **TestFlight internal testing only** after
   signing and declarations are authorized. Allow processing, add authorized
   App Store Connect testers (up to 100), install via TestFlight on iPhone and
   iPad. External family testing requires its own review of distribution,
   tester consent and Apple's beta review requirements. Do not submit for
   public App Store review or release.

References: [Apple upcoming requirements](https://developer.apple.com/news/upcoming-requirements/),
[TestFlight](https://developer.apple.com/testflight/),
[internal testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/),
[privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files),
[required-reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api),
[App Review guidelines, including Kids Category](https://developer.apple.com/app-store/review/guidelines/).

## 5. Physical device test matrix

Use the **same processed build** on each applicable device; include a smaller
Android phone, an Android tablet, a smaller iPhone and an iPad. Record model,
OS version, orientation, store/version/build, exact SHA, outcome, tester/date
and reproduction steps with a synthetic profile. Preserve screenshots/logs
without personal data. All entries below start **Not run** on physical devices.

| ID | Test / expected outcome | Physical results |
| --- | --- | --- |
| MOB-01 | Install from internal track; icon, launch and first-run setup work; no developer warnings | Not run |
| MOB-02 | Young learner reaches Little Life Adventures with few taps; picture-led Kitchen, Kindness, Tech and Word shortcuts easy to hit/read | Not run |
| MOB-03 | Phone portrait/landscape, tablet portrait/landscape, iPad split view if available: no clipping, inaccessible controls, or loss of retained play | Not run |
| MOB-04 | All three approved age bands: appropriate tasks/hints, direct entry, understandable success and retry | Not run |
| MOB-05 | Kitchen breakfast/lunch/dinner, ingredient play, recipe rewards and adult-only meal information; no duplicate reward on replay | Not run |
| MOB-06 | Kindness, robot/technology missions and bilingual vocabulary progression; stars and milestones unlock only at correct thresholds | Not run |
| MOB-07 | Fidel library/seven orders, tracing, assessed practice, reading and available audio; unrecorded pronunciations remain honest | Not run |
| MOB-08 | Switch English/Amharic, large text, display scaling, TalkBack/VoiceOver and reduced-motion preferences; Ethiopic glyphs render, labels/state conveyed | Not run |
| MOB-09 | Airplane mode cold launch, play, reopen; offline progress and rewards preserved after force-close and restart | Not run |
| MOB-10 | Two synthetic learner profiles: progress/rewards never leak, switching during a game preserves correct owner | Not run |
| MOB-11 | Backup/restore, native store reopen, data migration and gated deletion using synthetic profiles; no destructive tests on family data | Not run |
| MOB-12 | Interrupt with lock screen/home/rotation/audio focus; resume gracefully, no duplicate award or stuck modal | Not run |
| MOB-13 | Upgrade via same internal store track to a new higher build, verify existing synthetic learner data and unlocks | Not run |
| MOB-14 | Parent gate, support/privacy links, no unauthorized data collection, ads, tracking, external navigation or purchasing; document actual network/permission review | Not run |
| MOB-15 | Older supported OS and representative modern 16 KiB Android device: real install and core flows succeed; note untested combinations | Not run |

Stop rollout for data loss, incorrect rewards, leaked profile data, blocked
navigation, crashes, unsafe content or incorrect store declarations. Record
severity and exact repro, fix in a separate PR and repeat impacted tests. Do
not waive test or branch protections. Internal acceptance does not approve
commercial release; pricing, billing, content review, accessibility and legal
privacy gates remain blocked until separately approved.
