# Content packages and local maintainer tooling

Phase 15 is partial. The first slice supplies a shared Dart schema and local CLI;
the [separate runtime storage slice](content-runtime.md) adds transactional
activation and known-good rollback. The subsequent [gated teacher import/lesson
path](teacher-content-lessons.md) is implemented. No production content or
reviewer approval was invented.

## Data and identity

`mobile/lib/core/content` validates a data-only `fidel-content-package`, schema
string `1`, engine `fidel-content.1`, minimum app version and exact installed
`fidel-core-1` identity. Packages can overlay review metadata for existing
family/glyph/order IDs, never reinterpret their Unicode values. New authored
records use `content.<package-id>.<name>`. Progress continues to reference the
installed curriculum; importing content must not migrate learner data.

Record types cover references, rules, exceptions, vocabulary, images, audio,
reading pages, questions, game configuration, translations, prerequisites and
lessons. Each has exact fields, provenance, version, declared references and
review state. References resolve, asset dependencies have the right kind,
lesson/prerequisite cycles fail, and an approved record cannot depend on a
draft record. Core curriculum validation additionally requires the entire
transitive family/glyph/order selection to be reviewed for an approved lesson.

Draft/approved/rejected records are distinct. Approval/rejection requires a
reviewer, evidence reference, UTC calendar date and SHA-256 of the exact canonical
body; rejection also requires a reason. Publication approval binds the entire
snapshot, including entry review evidence. These are evidence records, not
reviewer authentication, signatures, license certification or proof of quality.
Human review and repository permissions remain necessary.

Limits: 4 MiB UTF-8 package, 1,024 records, 24 JSON nesting levels, bounded fields
and arrays, duplicate JSON keys rejected even with escaped spellings. Canonical
JSON sorts keys and normalizes safe integral numbers identically on Dart VM and
JavaScript. Only inline PNG/JPEG and MP3/WAV assets are accepted, at most 1 MiB
each, with exact byte count, canonical base64, SHA-256, signature and license
reference; PNG dimensions must match. This is structural validation, not full
media decoding, pronunciation review or device playback validation. No SVG,
HTML, scripts, remote executable content or external asset fetch is supported.
Package translations cannot replace application purchase/privacy/UI wording.

## Local commands

Run from `mobile` with the pinned Dart SDK after `flutter pub get`:

```powershell
dart run tool/content_tool.dart draft lesson-pack --source-id=SOURCE --source=REFERENCE --revision=REVISION --out=draft.json
dart run tool/content_tool.dart put-entry draft.json --entry-file=entry.json --out=edited.json
dart run tool/content_tool.dart preview edited.json
dart run tool/content_tool.dart review edited.json
dart run tool/content_tool.dart approve edited.json --entry=content.lesson-pack.NAME --reviewer=REVIEWER --reference=EVIDENCE --at=2026-12-18T12:00:00Z --hash=EXACT_HASH --out=reviewed-entry.json
dart run tool/content_tool.dart reject edited.json --reviewer=REVIEWER --reference=EVIDENCE --at=2026-12-18T12:00:00Z --hash=EXACT_HASH --reason=REASON --out=rejected.json
dart run tool/content_tool.dart version reviewed-entry.json --number=2 --out=v2.json
dart run tool/content_tool.dart export v2.json --out=export.json
dart run tool/content_tool.dart import export.json --out=validated.json
dart run tool/content_tool.dart rollback v2.json --previous-file=reviewed-package-v1.json --out=rollback.json
```

Approve dependencies before their dependents and finally approve the package
without `--entry`. Obtain hashes from `preview`/`review`; the tool never guesses
review evidence. Placeholder commands above are instructions, not actual review.
Changed record bodies require an increased record version. Version a published
package before editing it; package versions must increase. An edit conservatively
resets all record/publication approvals because core dependency effects can be
transitive. The prior output file retains the previous snapshot/evidence. A
version-only change preserves unchanged entry reviews and resets publication
review. Preview/review are read-only; all other commands require an exclusive new
output file and never replace an existing one. An interrupted CLI write can leave
an invalid new file; import revalidates it and no active package is modified.

The CLI and application-facing models use one validator, not separate schemas.
`crypto` 3.0.8 moved from direct dev to direct runtime dependency; the already
locked version, source and archive hash are unchanged. No admin backend,
framework, downloaded code, learner data or automatic transmission was added.

## Validation and remaining work

Fourteen model/command regressions cover duplicate keys/depth/bytes, stable
identity, exact schemas, draft gates, dependency kinds/cycles, nine text/config
types, executable assets, compatibility, review hashes/dates/provenance,
version/rejection/export/import and a complete synthetic reviewed lesson.
The browser suite imports these same tests. Synthetic test reviewers and
content are not educational approvals. The actual CLI created and previewed an
empty synthetic draft in ignored `.tools`; no production package was approved.

Runtime activation must explicitly support a record type before exposing it to
children. Authored schema coverage does not imply all media/game/reading runtime
consumers are delivered. Real content, translation, media/license review and
physical-device validation remain gates.
