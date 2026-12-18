# Phase 13 — Teacher reference and printable copy sheets

Based on `db9838504c9190c2929e94784b9d77b8b84d93e7`, the Family slice in
[PR #48](https://github.com/abyhai/fidel/pull/48). All six checks on that exact
base passed. Existing inventory, adaptive evidence and Family gate are reused.

The unlocked Family area opens Teacher Academy. It lists all existing families
with the catalog's actual review status and snapshot version. A learner picker
requests the existing explainable visual-matching plan for that learner/age:
exploration, due review or supported practice, with age-appropriate choice count.
It does not change the active learner or save an observation. These suggestions
are provisional, not a reading placement, diagnostic score or approved lesson
sequence. Reviewed lessons are displayed only when the catalog actually has them;
the bundled approved list remains empty. No pronunciation/stroke rules are added.

Each family can generate an original A4 look-and-copy PDF offline. It embeds the
existing Nunito/Noto Sans Ethiopic fonts, seven shown letters and optional empty
copy boxes, draft/review-pending wording, curriculum version and family ID.
There is no trace/stroke order, pronunciation, learner name, history or reward.
The four first/last-family bilingual samples and actual page renders are in
[the preview directory](../design/previews/phase-13-teacher/). PyMuPDF checks one
page, all seven extractable Ethiopic letters, embedded fonts, draft/version text
and content bounds; every rendered page was visually inspected. This is a PDF
render/print-layout check, not a physical printer or educator review.

## Local document port

`exportLocalDocument` accepts a bounded byte buffer and a fixed safe filename/MIME
allowlist; no arbitrary path or storage permission is accepted. The browser
creates a temporary Blob URL, requests a download and revokes the URL. Android
uses the system create-document picker and writes only to the returned URI;
cancellation clears the pending buffer. iOS presents the system activity sheet
from a temporary, backup-excluded file, with iPad popover positioning and reduced
motion honored. Completion/cancellation removes that temporary file. A process
termination may leave an OS-managed temporary file until cleanup by the OS; these
worksheets contain public reference data only. The app does not automatically
upload a document. A parent can select an OS/cloud destination themselves.

Export is an explicit action from the gated teacher area. The UI distinguishes
requested export, cancellation, unavailable capability and failure; a browser
download request is not proof the parent kept a file. Native picker/share sheet
behavior requires device validation in addition to platform builds.

## Dependency and validation boundaries

The pure Dart `pdf` library is pinned to 3.11.3 under Apache-2.0. Flutter 3.27 pins
vector_math 2.1.4; the newer 3.12.0 PDF release moves to 2.2.0, while later PDF
releases require a newer Dart SDK. No native plugin/framework, Pod change, backend,
external font service or downloaded executable content is introduced. The ten
new resolved dependencies and cached license hashes are recorded in
[the dependency record](evidence/phase-13-teacher/dependency-licenses.json).
The generator loads only bundled fonts and known glyphs; it does not parse
untrusted PDFs, archives, XML or image inputs. This scoped dependency check does
not substitute for the Phase 17 audit. See the upstream
[SDK compatibility table](https://pub.dev/packages/pdf/versions) and
[3.12.0 changes](https://pub.dev/packages/pdf/versions/3.12.0/changelog).

Regression coverage checks unsafe/oversized export requests, cancellation and
unavailable capability, actual bilingual PDFs, isolated no-write browsing,
320px/200% layouts and long supported-practice labels. Actual captures load all
bundled text and Material icon fonts. The full browser flow downloads a real
worksheet and checks unchanged learning before returning to the original flow.
Exact platform results and source hashes are recorded alongside the PR.

Outstanding: educator-approved curriculum/lessons and placement policy,
native-speaker approval, physical printer/native export/device accessibility
acceptance and lifetime purchase management (Phase 16). Phase 13 stays partial;
engineering may continue with those real gates explicit.

Local results: 612 native tests, 339 each actual Chrome/Edge tests, clean analysis, 201-file unchanged formatting, enforced offline lock and 62 Node tests pass. Five focused teacher tests also pass after strengthening expanded-export reachability assertions. Final production/HTML release builds pass (57.8s/92.8s), each with 41 offline assets. Four UI captures, four sample PDF text/font/bounds/render checks, and both full browser worksheet-download/no-progress/offline flows pass. Both actual browser PDFs independently pass font/text/render verification. See [exact results and source hashes](evidence/phase-13-teacher/local-validation.json) and [download verification](evidence/phase-13-teacher/browser-pdf-validation.json). Windows local validation does not establish Android/iOS picker behavior; exact-head native CI and physical export/printing remain separate.

Hosted follow-up: Android, iOS, Flutter, planning and Chrome passed on the original head. The Edge update fixture initially failed because its historical redundant-state array was consulted while another worker was still installing (see [failed job](https://github.com/abyhai/fidel/actions/runs/50337785222/job/155282010632)). The harness now waits for both initial registrations and a specifically observed failed worker with no pending install/waiting worker. Original cache absence, active-version and unchanged-data assertions remain; timeouts are unchanged. A regression rejects stale redundant events during replacement install. All 63 Node tests and four actual current/legacy Chrome/Edge update flows pass; [exact follow-up evidence](evidence/phase-13-teacher/update-race-validation.json). No application or native export source changed in this follow-up. Final exact-head CI remains a separate PR record.
