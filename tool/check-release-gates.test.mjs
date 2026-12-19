import test from 'node:test';
import assert from 'node:assert/strict';
import { checkReleaseGates, requiredGates } from './check-release-gates.mjs';

const candidateSha = 'a'.repeat(40);
function complete() {
  return { schemaVersion: 1, candidateSha, gates: requiredGates.map(id => ({
    id, status: 'passed', reason: 'Synthetic test fixture only', candidateSha,
    reviewer: 'test fixture', reviewedAt: '2026-12-18T12:00:00Z', evidence: ['fixture:test'],
  })) };
}
test('complete record is bound to requested candidate', () => {
  assert.equal(checkReleaseGates(complete(), candidateSha).complete, true);
  assert.equal(checkReleaseGates(complete(), 'b'.repeat(40)).complete, false);
});
test('pending decisions are valid records but block completion', () => {
  const record = complete();
  record.gates[0] = { id: requiredGates[0], status: 'blocked', reason: 'Owner decision pending' };
  const result = checkReleaseGates(record);
  assert.deepEqual(result.errors, []);
  assert.deepEqual(result.blocked, [requiredGates[0]]);
  assert.equal(result.complete, false);
});
test('missing, duplicate and unknown gates cannot clear release', () => {
  for (const mutate of [r => r.gates.pop(), r => r.gates.push(r.gates[0]), r => r.gates.push({ id: 'invented' })]) {
    const record = complete(); mutate(record);
    assert.equal(checkReleaseGates(record).complete, false);
  }
});
test('passed gates require actual review metadata and matching source', () => {
  for (const [field, value] of Object.entries({ candidateSha: 'b'.repeat(40), reviewer: '', reviewedAt: '2026-02-30T12:00:00Z', evidence: [], reason: '', status: 'waived' })) {
    const record = complete(); record.gates[0][field] = value;
    assert.equal(checkReleaseGates(record).complete, false, field);
  }
});
test('malformed records fail closed', () => {
  for (const value of [null, {}, { schemaVersion: 1, candidateSha: 'main', gates: [] }]) {
    assert.equal(checkReleaseGates(value).complete, false);
  }
});
