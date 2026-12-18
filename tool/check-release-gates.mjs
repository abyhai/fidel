import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

export const requiredGates = [
  'owner-commerce', 'operator-contact-countries', 'trusted-billing',
  'content-language-audio', 'security-privacy-licenses',
  'physical-devices-accessibility', 'supervised-family-beta',
  'signed-artifacts-store-validation', 'exact-candidate-ci',
  'store-materials-support', 'owner-final-release',
];

// Validates the evidence record, not the truth or adequacy of human approvals.
export function checkReleaseGates(record, candidate) {
  const errors = [];
  const blocked = [];
  const sha = /^[a-f0-9]{40}$/;
  if (!record || record.schemaVersion !== 1) errors.push('schemaVersion must be 1');
  if (!sha.test(record?.candidateSha ?? '')) errors.push('candidateSha must be a full commit SHA');
  if (candidate !== undefined && (!sha.test(candidate) || candidate !== record?.candidateSha)) {
    errors.push('requested candidate does not match candidateSha');
  }
  const gates = Array.isArray(record?.gates) ? record.gates : [];
  for (const id of requiredGates) {
    const matches = gates.filter(gate => gate?.id === id);
    if (matches.length !== 1) {
      errors.push(`${id}: expected exactly one gate`);
      continue;
    }
    const gate = matches[0];
    if (!['pending', 'blocked', 'passed'].includes(gate.status)) errors.push(`${id}: invalid status`);
    if (typeof gate.reason !== 'string' || !gate.reason.trim()) errors.push(`${id}: reason required`);
    if (gate.status !== 'passed') blocked.push(id);
    if (gate.status === 'passed') {
      if (gate.candidateSha !== record.candidateSha) errors.push(`${id}: stale evidence candidate`);
      if (typeof gate.reviewer !== 'string' || !gate.reviewer.trim()) errors.push(`${id}: reviewer required`);
      if (typeof gate.reviewedAt !== 'string' || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(gate.reviewedAt) ||
          !Number.isFinite(Date.parse(gate.reviewedAt)) || new Date(gate.reviewedAt).toISOString() !== gate.reviewedAt.replace('Z', '.000Z')) {
        errors.push(`${id}: valid UTC review timestamp required`);
      }
      if (!Array.isArray(gate.evidence) || !gate.evidence.length ||
          gate.evidence.some(value => typeof value !== 'string' || !value.trim())) errors.push(`${id}: evidence references required`);
    }
  }
  for (const gate of gates) if (!requiredGates.includes(gate?.id)) errors.push('unknown gate');
  return { errors, blocked, complete: errors.length === 0 && blocked.length === 0 };
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    const args = process.argv.slice(2);
    const file = args.find(arg => !arg.startsWith('--')) ?? 'docs/release-gates.json';
    const candidate = args.find(arg => arg.startsWith('--candidate='))?.slice(12);
    const result = checkReleaseGates(JSON.parse(readFileSync(file, 'utf8')), candidate);
    console.log(JSON.stringify(result, null, 2));
    process.exitCode = result.errors.length || (args.includes('--require-complete') && !result.complete) ? 1 : 0;
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
