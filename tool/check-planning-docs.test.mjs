import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, unlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import test from 'node:test';
import { checkPlanningDocs } from './check-planning-docs.mjs';

function fixture(t) {
  const root = mkdtempSync(join(tmpdir(), 'fidel-planning-'));
  t.after(() => {
    const absolute = resolve(root);
    if (dirname(absolute) !== resolve(tmpdir()) || !basename(absolute).startsWith('fidel-planning-')) {
      throw new Error('Refusing to remove a path outside the test fixture directory.');
    }
    rmSync(absolute, { recursive: true, force: true });
  });
  mkdirSync(join(root, 'docs/prompts'), { recursive: true });
  writeFileSync(join(root, 'AGENTS.md'), '[Roadmap](docs/remaining-development-roadmap.md)\n');
  writeFileSync(join(root, 'docs/current-implementation-audit.md'), '[Instructions](../AGENTS.md)\n');
  const roadmap = [];
  const status = ['| Phase | Status | Requirements | Evidence |', '| --- | --- | --- | --- |'];
  for (let index = 0; index < 20; index++) {
    const phase = String(index).padStart(2, '0');
    roadmap.push(`- [${index === 0 ? 'x' : ' '}] [Phase ${phase} — Example](prompts/${phase}-example.md)`);
    status.push(`| ${phase} | ${index === 0 ? 'Complete' : 'Not started'} | Example | ${index === 0 ? '[audit](current-implementation-audit.md)' : 'Pending'} |`);
    writeFileSync(join(root, `docs/prompts/${phase}-example.md`), '[Instructions](../../AGENTS.md)\n');
  }
  writeFileSync(join(root, 'docs/remaining-development-roadmap.md'), roadmap.join('\n'));
  writeFileSync(join(root, 'docs/implementation-status.md'), status.join('\n'));
  return root;
}

function edit(root, document, transform) {
  const filename = join(root, document);
  writeFileSync(filename, transform(readFileSync(filename, 'utf8')));
}

test('a complete fixture validates all twenty phases and local links', (t) => {
  const result = checkPlanningDocs(fixture(t));
  assert.deepEqual(result.errors, []);
  assert.equal(result.documentsChecked, 24);
  assert.equal(result.phasesChecked, 20);
});

test('a missing roadmap phase is rejected', (t) => {
  const root = fixture(t);
  edit(root, 'docs/remaining-development-roadmap.md', (text) => text.split('\n').filter((line) => !line.includes('Phase 03')).join('\n'));
  assert.match(checkPlanningDocs(root).errors.join('\n'), /Roadmap: phase 03 must appear exactly once \(found 0\)/);
});

test('a duplicate roadmap phase is rejected', (t) => {
  const root = fixture(t);
  edit(root, 'docs/remaining-development-roadmap.md', (text) => `${text}\n- [ ] [Phase 03 — Duplicate](prompts/03-example.md)`);
  assert.match(checkPlanningDocs(root).errors.join('\n'), /Roadmap: phase 03 must appear exactly once \(found 2\)/);
});

test('missing or duplicate status rows are rejected', (t) => {
  const root = fixture(t);
  edit(root, 'docs/implementation-status.md', (text) => `${text.split('\n').filter((line) => !line.startsWith('| 04 |')).join('\n')}\n| 05 | Partial | Example | Pending |`);
  const errors = checkPlanningDocs(root).errors.join('\n');
  assert.match(errors, /Status: phase 04 must appear exactly once \(found 0\)/);
  assert.match(errors, /Status: phase 05 must appear exactly once \(found 2\)/);
});

test('a broken local Markdown link is rejected', (t) => {
  const root = fixture(t);
  edit(root, 'AGENTS.md', (text) => `${text}\n[Missing](docs/missing.md)`);
  assert.match(checkPlanningDocs(root).errors.join('\n'), /AGENTS.md: missing local link target "docs\/missing.md"/);
});

test('a missing phase prompt is rejected', (t) => {
  const root = fixture(t);
  unlinkSync(join(root, 'docs/prompts/08-example.md'));
  assert.match(checkPlanningDocs(root).errors.join('\n'), /phase 08 must link to an existing docs\/prompts\/08-\*\.md prompt/);
});

for (const mismatch of ['unchecked complete', 'checked incomplete']) {
  test(`a ${mismatch} phase is rejected`, (t) => {
    const root = fixture(t);
    if (mismatch === 'unchecked complete') {
      edit(root, 'docs/remaining-development-roadmap.md', (text) => text.replace('- [x] [Phase 00', '- [ ] [Phase 00'));
    } else {
      edit(root, 'docs/remaining-development-roadmap.md', (text) => text.replace('- [ ] [Phase 01', '- [x] [Phase 01'));
    }
    assert.match(checkPlanningDocs(root).errors.join('\n'), /roadmap checkbox must be checked if and only if status is Complete/);
  });
}

test('a Complete status requires an evidence link', (t) => {
  const root = fixture(t);
  edit(root, 'docs/implementation-status.md', (text) => text.replace('[audit](current-implementation-audit.md)', 'Evidence pending'));
  assert.match(checkPlanningDocs(root).errors.join('\n'), /complete phase 00 needs at least one evidence link/);
});

test('an invalid status is rejected', (t) => {
  const root = fixture(t);
  edit(root, 'docs/implementation-status.md', (text) => text.replace('| 06 | Not started |', '| 06 | Done |'));
  assert.match(checkPlanningDocs(root).errors.join('\n'), /phase 06 has invalid status "Done"/);
});

test('Complete rows may cite a defined reference-style evidence link', (t) => {
  const root = fixture(t);
  edit(root, 'docs/implementation-status.md', (text) => `${text.replace('[audit](current-implementation-audit.md)', '[audit][audit-evidence]')}\n[audit-evidence]: current-implementation-audit.md`);
  assert.deepEqual(checkPlanningDocs(root).errors, []);
});

test('local paths may be encoded, root-relative, reference links or angle-wrapped', (t) => {
  const root = fixture(t);
  writeFileSync(join(root, 'docs/with space.md'), 'A local target.');
  edit(root, 'AGENTS.md', (text) => `${text}\n[Root](/docs/with%20space.md#details)\n[Angle](<docs/with space.md>)\n[Reference][local]\n[local]: docs/with%20space.md "Title"\n[External](https://example.com/absent)\n[Section](#local)\n\`\`\`md\n[Example](missing-example.md)\n\`\`\``);
  assert.deepEqual(checkPlanningDocs(root).errors, []);
});
