# Candidate release evidence record

[release-gates.json](release-gates.json) records eleven required release gates.
All currently remain blocked. The initial SHA is the reviewed SQLite follow-up
source, not a selected commercial release candidate. Historical test evidence
remains in the [handoff](phases-12-19-handoff.md); it does not clear these gates.

Run `node tool/check-release-gates.mjs` to validate the record structure.
Planning CI runs this command and the validator regressions; success permits
tracking incomplete work and does not mean release approval.

For a final candidate, set `candidateSha` to its full commit SHA, then run:

```text
node tool/check-release-gates.mjs --candidate=<full-release-SHA> --require-complete
```

This mode fails for any blocked/pending gate, missing or duplicate gate,
malformed record or candidate mismatch. A passed gate must include `reason`,
`reviewer`, `reviewedAt` (UTC, for example `2026-12-18T12:00:00Z`), a nonempty
`evidence` list of report references and `candidateSha` matching the candidate.
Changing the candidate invalidates earlier passed gates until reviewers
explicitly assess applicability and record evidence for the new source.

The validator checks metadata, not evidence authenticity, completeness or human
qualification. Reviewers must inspect reports and actual artifacts. It neither
uploads nor signs artifacts, enables billing, grants entitlement, creates a
release workflow nor authorizes distribution. Do not put secrets, child data or
private beta participant/contact information in this committed record.

Use the [native QA matrix and beta protocol](native-integration-qa.md) for actual
device observations. Use [the owner package](release-toolchain.md) for the
concrete commercial, signing, support and final approval evidence. Keep every
unexecuted check blocked or pending; never infer acceptance from an emulator
test, unsigned artifact or engineering PR.
