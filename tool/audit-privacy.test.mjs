import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { hostedPackages, inspectPrivacySources, auditPrivacy } from './audit-privacy.mjs';

test('real locked inventory is complete and archive hashes are retained', async () => {
  const packages = hostedPackages(await readFile('mobile/pubspec.lock', 'utf8'));
  assert.equal(packages.find(p => p.name === 'crypto').version, '3.0.8');
  assert.ok(packages.length > 50);
  assert.ok(packages.every(p => /^[a-f0-9]{64}$/.test(p.archiveSha256)));
  assert.ok(!packages.some(p => p.name === 'flutter'));
});
test('malformed lock metadata cannot silently disappear from audit', () => {
  assert.throws(() => hostedPackages('packages:\n  injected:\n    source: hosted\n    version: "1"\n'), /Incomplete/);
  assert.throws(() => hostedPackages('not a lockfile'), /Invalid/);
});
test('network/telemetry/private-key changes are review findings, without secret values', () => {
  const files = {
    'mobile/lib/leak.dart': "import 'package:http/http.dart';\nimport 'package:firebase_analytics/firebase_analytics.dart';\nfinal client = HttpClient();\nconst secret = '-----BEGIN PRIVATE KEY-----';",
    'mobile/ios/Runner/Leak.swift': 'import Foundation\nlet session = URLSession.shared',
  };
  const findings = inspectPrivacySources(files);
  assert.ok(findings.some(f => f.rule === 'unapproved-telemetry-import'));
  assert.equal(findings.filter(f => f.rule === 'direct-network-call-needs-review').length, 2);
  assert.ok(findings.some(f => f.rule === 'possible-embedded-credential'));
  assert.ok(!JSON.stringify(findings).includes('BEGIN'));
});
test('comments do not trigger network findings; local document APIs remain allowed', () => {
  assert.deepEqual(inspectPrivacySources({'mobile/lib/local.dart': "// HttpClient()\n/* import 'package:http/http.dart'; */\nimport 'package:web/web.dart';\nfinal blob = web.Blob();\nfinal url = web.URL.createObjectURL(blob);"}), []);
});
test('release sensitive permissions and backup drift fail; debug internet is separate', () => {
  const findings = inspectPrivacySources({
    'mobile/android/app/src/main/AndroidManifest.xml': '<manifest><uses-permission android:name="android.permission.CAMERA"/><uses-permission android:name="android.permission.INTERNET"/><application android:allowBackup="false"/></manifest>',
    'mobile/android/app/src/debug/AndroidManifest.xml': '<uses-permission android:name="android.permission.INTERNET"/>',
  });
  assert.equal(findings.length, 3);
  assert.ok(findings.every(f => f.path.includes('/main/')));
});
test('actual source audit has no tripwire findings and reports limits explicitly', async () => {
  const report = await auditPrivacy('.', { now: new Date('2026-12-18T00:00:00Z') });
  assert.deepEqual(report.findings, []);
  assert.equal(report.observations.androidOsBackupAllowed, true);
  assert.equal(report.observations.debugNetworkPermission, true);
  assert.ok(report.limits.length >= 4);
  assert.ok(report.packages.every(p => p.review === 'manual-review-required'));
  assert.ok(report.sources.some(s => s.path.endsWith('content_repository.dart')));
  assert.ok(report.assets.some(a => a.path.endsWith('Nunito.ttf')));
  assert.ok(report.assets.every(a => a.bytes > 0 && /^[a-f0-9]{64}$/.test(a.sha256)));
});
