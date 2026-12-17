# Actual Flutter browser development preview

This target runs the existing `FidelKidsApp`, its premium artwork, bundled fonts and learning screens. It is a development preview for demonstration profiles. The static design gallery remains a separate reference. No public deployment or production child-data collection is approved by this milestone.

## Storage and platform boundary

`LearningRepository` extends the existing profile contract with the current mastery, review and report operations. Riverpod opens this interface through conditional platform factories. Android/iOS continue to open **the same `fidel_profiles.sqlite` file and schema version 2** with the existing SQLite adapter. Browser code does not import native FFI or path-provider code.

The browser adapter uses the official `web` 1.1.1 package through Dart JS interop, promoting the already-locked version to a direct dependency. IndexedDB database `fidel_kids_learning_v1` has database/record schema 1. `profiles` stores pseudonymous ID, age band and list position. `mastery` stores the same provisional per-learner/glyph attempt, correct, streak and due-time aggregates as native SQLite. Profile deletion cascades within a transaction. This phase adds no attempt history, new learning thresholds, cloud service, analytics or synchronization.

Both stores participate in each mutation transaction. Concurrent tab increments are atomic. Profile replacement compares the current ordered IDs/age bands with that connection's last successful open/load/save snapshot inside the transaction; conflicting edits fail before writes. Reload the family list before retrying. This is conflict rejection, without a persisted revision or automatic merge. Unknown schema versions, invalid records, storage unavailability and blocked connections fail visibly, with retry and no destructive reset or in-memory fallback. Open connections are closed when providers are disposed, including a connection that finishes opening after disposal.

Retry also reopens a connection that became unavailable after initial success. Report retry invalidates storage; Family save failure refreshes its cached list; practice retains a reopen flag independently of hint/notice state. A failed save does not advance the question. Retrying keeps the original session's learner binding even if the active selection changed. Unique event IDs and cross-game session history remain Phase 04 work.

Browser records are local to the browser profile **and origin** (scheme, host, port), separate from mobile data. Clearing site data, private browsing or browser storage eviction can remove them. An IndexedDB transaction is not a cloud backup. The ignored experimental preview's `fidel-kids-browser-preview-v1` localStorage is neither imported nor deleted. Use demonstration learners in previews.

Language, selected learner and companion remain session-only until Phase 03. Refresh preserves saved profiles/mastery, but reselect the learner to resume practice. Existing uncommitted game rounds are not reconstructed as completed history.

## Build and local launch

Use Flutter **3.27.4 / Dart 3.6.2** and Node **22+**. From `mobile`, resolve the committed lockfile and build:

```text
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build web --release --base-href /fidel/ --no-web-resources-cdn
```

From the repository root, finalize offline caching and serve the actual production entry on loopback:

```text
node tool/prepare-web-offline.mjs --build=mobile/build/web
node tool/serve-web.mjs
```

Open `http://127.0.0.1:4872/fidel/`. Keep the same port to keep the same storage origin. The server binds only `127.0.0.1`, serves only the build directory and does not publish the app. `/fidel/` is the reviewed GitHub Pages-style base path, not evidence of a public deployment. For a root-hosted build use `--base-href /`; rerun the offline finalizer after every build.

The pinned Flutter service-worker template assumes an origin-root path. The reviewed finalizer verifies its expected template and asset hashes before generating a worker scoped to the actual base path. It caches the full local build before activating, normalizes navigation queries to the cached index and isolates its caches by scope/build. It never touches learning records. The first load must finish downloading assets online before offline use. A future build activates only after a successful complete install. Existing tabs can keep the earlier version active; close all tabs for this preview and reopen it to adopt a waiting update. The worker does not force a reload during a learning activity. Offline behavior applies to the installed preview assets and currently implemented activities, not to absent pronunciation recordings or future network features.

## Automated browser checks

Run the IndexedDB contract and failure tests from `mobile`:

```text
flutter test --platform chrome --web-renderer html test/browser_repository_test.dart --reporter expanded
```

Set `CHROME_EXECUTABLE` to the installed Edge executable to run the same browser tests in Edge. The top-level grouped entry avoids a nested Windows path-escaping defect in the pinned Flutter test launcher. It registers all backend-specific and shared contract cases without changing their assertions. The native suite has its own file-backed SQLite entry for the shared contract; browser-only tests are platform-tagged and excluded from native execution. The pinned SDK supports the explicitly selected HTML test renderer but reports its deprecation; the standard production build is checked separately with its normal renderer.

The pinned Flutter browser-test launcher itself supplies `--headless`, `--disable-gpu` and `--no-sandbox`; this repository does not add them. The separate release-app smoke runner uses owned browser profiles with the browser sandbox intact and no unsafe renderer flags. Their evidence boundaries are recorded separately.

The synthetic-data smoke entry is separate from the production build:

```text
flutter build web --release --web-renderer html --base-href /fidel/ --no-web-resources-cdn --target tool/browser_smoke.dart --output build/web-smoke
```

Then, from the repository root:

```text
node tool/prepare-web-offline.mjs --build=mobile/build/web-smoke
node tool/run-web-smoke.mjs --browser=chrome
node tool/run-web-smoke.mjs --browser=edge
node --test tool/prepare-web-offline.test.mjs tool/serve-web.test.mjs
```

The test entry starts the real app with an isolated synthetic IndexedDB and a test-only seed/inspect bridge. That bridge is absent from `lib/main.dart` and the production build. Its HTML renderer is explicitly selected for semantic UI automation. The runner launches owned headless profiles, checks Home/Learn/Play/Read/Family, bundled fonts and honest missing-audio state, reloads the entire Dart app, verifies saved data, stops its origin server and reloads offline. It captures a narrow screen and cleans up only its own synthetic data/profile. Artifacts are ignored under `mobile/build/web-smoke-artifacts/`; CI uploads short-lived artifacts for review. These checks do not substitute for physical Android/iOS, screen-reader, educator or family-beta evidence.

## Validation record

Phase 01 merged through [PR #24](https://github.com/abyhai/fidel/pull/24), merge `0a8f43a3ceba57cca271fb74f49fc3c4fcb7c1c1`, after all six exact-head checks passed on `8c3da6765b9b93e5e71d70392f182d031bde706d`: [Flutter](https://github.com/abyhai/fidel/actions/runs/50122771178), [Chrome/Edge](https://github.com/abyhai/fidel/actions/runs/50122771466), [Android/iOS](https://github.com/abyhai/fidel/actions/runs/50122771253) and [planning docs](https://github.com/abyhai/fidel/actions/runs/50122771250). Those native jobs still generated temporary wrappers; permanent-project evidence belongs to Phase 02. Local tools: Flutter 3.27.4 / Dart 3.6.2 / Node 25.8.0 on Windows; CI pins Node 22 and Flutter 3.27.4.

| Check | Actual result |
| --- | --- |
| `flutter analyze` | PASS, no issues; [output](evidence/phase-01/analyze.txt). |
| Native unit/widget/file-backed storage suite | PASS, 70 tests (53 preserved + 10 shared SQLite contracts + 3 provider lifecycle/retry + 4 later-closed-connection recovery tests); [output](evidence/phase-01/native-tests.txt). |
| Actual Chrome IndexedDB suite | PASS, 31 tests (21 backend-specific + 10 shared contracts), HTML test renderer; [output](evidence/phase-01/browser-chrome-tests.txt). |
| Actual Edge IndexedDB suite | PASS, the same 31 tests and renderer; [output](evidence/phase-01/browser-edge-tests.txt). |
| Node automation | PASS, 26 tests (12 planning, 13 offline finalizer/worker, 1 loopback server). |
| Lockfile enforcement | PASS, unchanged resolution with `--enforce-lockfile`; [output](evidence/phase-01/pub-get.txt). |
| Changed/new Dart formatting | PASS, 20 files, no changes. Earlier unrelated format debt remains for Phase 02. |
| Production build | PASS, standard CanvasKit release entry, `/fidel/`, local renderer resources; [output](evidence/phase-01/production-build.txt). |
| Isolated automation build | PASS, HTML release test entry, separate output; [output](evidence/phase-01/smoke-build.txt). |
| Actual release-app navigation | PASS in Chrome 158.0.8127.108 and Edge 159.0.4402.55: normal CanvasKit production Home/Learn/Play/Read/Family on a separate origin, no smoke bridge; [Chrome result](evidence/phase-01/chrome-smoke.json), [Edge result](evidence/phase-01/edge-smoke.json). |
| Refresh/offline | PASS in both: a new Dart boot after full reload, identical saved synthetic profiles/mastery, then full reload with network emulation offline **and the origin server stopped**. HTML test entry, `/fidel/?smokeDatabase=…`; both results above record the boundaries. |
| Fonts/audio/responsive | Both smoke runs verified loaded bundled Nunito/Noto Sans Ethiopic, disabled unapproved pronunciation, all five destinations offline and narrow/reduced-motion rendering, with no uncaught exceptions. |
| Visible local app | Served the normal production entry at `http://127.0.0.1:4872/fidel/` (HTTP 200) and visually inspected it in the existing user's Chrome at a narrow window. This is local launch evidence, not public deployment. |

Source cross-review found no unresolved blocker in the platform boundary, data preservation, storage transactions, loader, offline worker, loopback server or test isolation. The later-closed-connection finding was fixed and covered by four widget regressions. The production [desktop capture](evidence/phase-01/production-home.png) and automation [320px capture](evidence/phase-01/home-320.png) were visually inspected; the existing premium design is preserved. Result JSONs normalize ephemeral loopback origins and synthetic database names only.

The pinned build emits a missing `CupertinoIcons` font warning, although all app-owned icons use the existing custom set. Native platform back-button typography must be reviewed during Phase 02. Permanent native wrappers and committed-wrapper native builds remain Phase 02 work. Approved pronunciation assets, persisted preferences, Safari, physical devices, screen readers and public deployment are outside this milestone's passed evidence.
