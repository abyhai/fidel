import { createHash } from 'node:crypto';
import { readFile, readdir } from 'node:fs/promises';
import { resolve, relative, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const digest = value => createHash('sha256').update(value).digest('hex');
const prohibitedDependencies = /^(?:firebase_(?:analytics|crashlytics)|google_mobile_ads|facebook_app_events|appsflyer_sdk|adjust_sdk|amplitude_flutter|mixpanel_flutter|sentry_flutter)$/;
const prohibitedModules = /(?:firebase_analytics|firebase_crashlytics|google_mobile_ads|facebook_app_events|appsflyer|adjust_sdk|amplitude_flutter|mixpanel_flutter|sentry_flutter|com\.google\.android\.gms\.ads|com\.facebook\.appevents|FirebaseAnalytics)/;
const stripComments = text => text.replace(/("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|\/\/[^\n]*|\/\*[\s\S]*?\*\//g,
  (token, quoted) => quoted ?? token.replace(/[^\n]/g, ' '));

export function hostedPackages(lock) {
  const result = [];
  for (const match of lock.matchAll(/^  ([a-z][a-z0-9_]*):\r?\n([\s\S]*?)(?=^  [a-z][a-z0-9_]*:|^sdks:|(?![\s\S]))/gm)) {
    const [, name, body] = match;
    if (!/^    source: hosted\r?$/m.test(body)) continue;
    const version = body.match(/^    version: "([^"]+)"\r?$/m)?.[1];
    const sha256 = body.match(/^      sha256: "?([a-f0-9]{64})"?\r?$/m)?.[1];
    if (!version || !/^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$/.test(version) || !sha256) throw new Error(`Incomplete locked package metadata: ${name}`);
    result.push({ name, version, archiveSha256: sha256 });
  }
  if (!result.length || new Set(result.map(p => p.name)).size !== result.length) throw new Error('Invalid lockfile inventory');
  return result;
}

/// Conservative source tripwires, not a compiler, binary audit or compliance test.
export function inspectPrivacySources(files) {
  const findings = [];
  const add = (path, rule) => findings.push({ path, rule });
  for (const [path, original] of Object.entries(files)) {
    const code = stripComments(original);
    if (/\.(dart|kt|java|swift)$/.test(path)) {
      const imports = code.match(/^\s*import\s+[^;\n]+/gm) ?? [];
      if (imports.some(line => prohibitedModules.test(line))) add(path, 'unapproved-telemetry-import');
      if (imports.some(line => /['"](?:dart:(?:io|html)|package:(?:http|dio)\/)|\b(?:java\.net|okhttp3|Alamofire)\b/.test(line))) add(path, 'direct-network-capable-import-needs-review');
      if (/\b(?:HttpClient|WebSocket|XMLHttpRequest|URLSession|OkHttpClient)\s*[.(]|\b(?:fetch|sendBeacon)\s*\(/.test(code)) add(path, 'direct-network-call-needs-review');
      if (/-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----|\bAKIA[A-Z0-9]{16}\b|\bsk_live_[A-Za-z0-9]{16,}\b/.test(original)) add(path, 'possible-embedded-credential');
    }
    if (path.endsWith('/src/main/AndroidManifest.xml')) {
      const permissions = [...code.matchAll(/<uses-permission\b[^>]*android:name="([^"]+)"/g)].map(m => m[1]);
      if (permissions.some(p => /(?:AD_ID|RECORD_AUDIO|READ_CONTACTS|ACCESS_(?:FINE|COARSE)_LOCATION|CAMERA|READ_EXTERNAL_STORAGE|WRITE_EXTERNAL_STORAGE)$/.test(p))) add(path, 'unapproved-sensitive-permission');
      if (permissions.includes('android.permission.INTERNET')) add(path, 'release-network-permission-needs-review');
      if (!/android:allowBackup="true"/.test(code)) add(path, 'owner-approved-backup-policy-drift');
    }
  }
  return findings;
}

async function walk(directory, files = []) {
  for (const item of await readdir(directory, { withFileTypes: true })) {
    if (item.isSymbolicLink()) throw new Error('Source audit does not follow symbolic links');
    const path = join(directory, item.name);
    if (item.isDirectory()) await walk(path, files);
    else if (/\.(?:dart|kt|java|swift|xml|plist|js|mjs|html|css)$/.test(item.name)) files.push(path);
  }
  return files;
}

async function assetInventory(directory, root, files = []) {
  for (const item of await readdir(directory, { withFileTypes: true })) {
    if (item.isSymbolicLink()) throw new Error('Asset audit does not follow symbolic links');
    const path = join(directory, item.name);
    if (item.isDirectory()) await assetInventory(path, root, files);
    else {
      const bytes = await readFile(path);
      files.push({ path: relative(root, path).replaceAll('\\', '/'), bytes: bytes.length, sha256: digest(bytes), review: 'provenance-and-license-review-required' });
    }
  }
  return files;
}

export async function auditPrivacy(root, { cacheDirectory = null, now = new Date() } = {}) {
  root = resolve(root);
  const files = {};
  // Deliberately exclude tests, build outputs, Pods, caches and user data.
  for (const directory of ['mobile/lib', 'mobile/android/app/src', 'mobile/ios/Runner', 'mobile/web']) {
    for (const path of await walk(join(root, directory))) files[relative(root, path).replaceAll('\\', '/')] = await readFile(path, 'utf8');
  }
  const lock = await readFile(join(root, 'mobile/pubspec.lock'), 'utf8');
  const packages = hostedPackages(lock);
  const findings = inspectPrivacySources(files);
  for (const p of packages) if (prohibitedDependencies.test(p.name)) findings.push({ path: 'mobile/pubspec.lock', rule: 'unapproved-telemetry-dependency', package: p.name });
  const licenses = [];
  for (const p of packages) {
    let license = null;
    if (cacheDirectory) {
      try { license = await readFile(join(resolve(cacheDirectory), 'hosted', 'pub.dev', `${p.name}-${p.version}`, 'LICENSE'), 'utf8'); }
      catch (error) { if (error.code !== 'ENOENT') throw error; }
    }
    licenses.push({ ...p, licenseSha256: license == null ? null : digest(license),
      licenseHeader: license == null ? null : license.split(/\r?\n/).slice(0, 5).join('\n'), review: 'manual-review-required' });
  }
  return {
    schemaVersion: '1', auditedAt: now.toISOString(), scope: 'source-and-locked-public-packages',
    sources: Object.entries(files).sort(([a], [b]) => a.localeCompare(b)).map(([path, source]) => ({ path, sha256: digest(source) })),
    lockSha256: digest(lock), packages: licenses, assets: await assetInventory(join(root, 'mobile/assets'), root), findings,
    observations: {
      androidOsBackupAllowed: /android:allowBackup="true"/.test(files['mobile/android/app/src/main/AndroidManifest.xml'] ?? ''),
      iosBackupPolicy: 'Application Support normally eligible; owner approval and device validation recorded separately',
      debugNetworkPermission: /android.permission.INTERNET/.test(files['mobile/android/app/src/debug/AndroidManifest.xml'] ?? ''),
      productionPurchaseGateway: 'See source evidence; default unavailable is not store verification',
    },
    limits: ['Tripwires do not prove absence of all network behavior or embedded secrets',
      'Dart/native tripwires and web source hashes; loader policy and runtime requests have separate checks',
      'Native/Flutter/OS dependencies and actual release binaries require separate review',
      'License headers/hashes are inventory, not license approval',
      'No legal compliance or store-readiness determination'],
  };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    const options = Object.fromEntries(process.argv.slice(2).map(arg => {
      const match = /^--(root|cache)=(.+)$/.exec(arg);
      if (!match) throw new Error('Use --root=PATH [--cache=PUB_CACHE]');
      return [match[1], match[2]];
    }));
    const report = await auditPrivacy(options.root ?? '.', { cacheDirectory: options.cache });
    console.log(JSON.stringify(report, null, 2));
    if (report.findings.length) process.exitCode = 1;
  } catch (error) { console.error(`Privacy inventory failed: ${error.message}`); process.exitCode = 1; }
}
