import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, unlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve, win32 } from 'node:path';
import test from 'node:test';
import vm from 'node:vm';
import { prepareWebOffline, resourcePathIsContained } from './prepare-web-offline.mjs';

const reference = readFileSync(new URL('./flutter-service-worker-3.27.template.txt', import.meta.url), 'utf8').replaceAll('\r\n', '\n');
const flutterTemplate = reference.slice(reference.indexOf('// END_REFERENCE_HEADER\n') + '// END_REFERENCE_HEADER\n'.length).trimEnd();
const core = ['main.dart.js', 'index.html', 'flutter_bootstrap.js', 'assets/AssetManifest.bin.json', 'assets/FontManifest.json'];
const digest = (bytes) => createHash('md5').update(bytes).digest('hex');

function fixture(t, basePath = '/fidel/', modifications = {}) {
  const temporaryRoot = realpathSync(tmpdir());
  const root = mkdtempSync(join(temporaryRoot, 'fidel-web-offline-'));
  t.after(() => {
    const target = realpathSync(root);
    if (dirname(target) !== temporaryRoot || !basename(target).startsWith('fidel-web-offline-')) throw new Error('Unsafe fixture cleanup target');
    rmSync(target, { recursive: true, force: true });
  });
  const files = new Map(Object.entries({
    'index.html': `<html><head><base href="${basePath}"></head><body>Fidel</body></html>`,
    'main.dart.js': '// Test data; never execute the generated application.',
    'flutter.js': '// Loader fixture',
    'flutter_bootstrap.js': '// Bootstrap fixture',
    'assets/AssetManifest.bin.json': '{}',
    'assets/FontManifest.json': '[]',
    'assets/fonts/NotoSansEthiopic.ttf': 'font fixture',
    'assets/mascots/buna.webp': 'mascot fixture',
    ...modifications,
  }).map(([path, bytes]) => [path, Buffer.from(bytes)]));
  for (const [path, bytes] of files) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), bytes);
  }
  const resources = Object.fromEntries([...files].map(([path, bytes]) => [path, digest(bytes)]));
  resources['/'] = resources['index.html'];
  const source = flutterTemplate.replace('$$RESOURCES_MAP', () => JSON.stringify(resources))
    .replace('$$CORE_LIST', () => JSON.stringify(core));
  const workerPath = join(root, 'flutter_service_worker.js');
  writeFileSync(workerPath, source);
  return { root, files, resources, source, workerPath, basePath };
}

function generated(fixtureData) {
  const result = prepareWebOffline({ buildDirectory: fixtureData.root });
  return { ...result, source: readFileSync(fixtureData.workerPath, 'utf8') };
}

class MemoryCaches {
  constructor() { this.entries = new Map(); this.deleted = []; }
  async keys() { return [...this.entries.keys()]; }
  async delete(name) { this.deleted.push(name); return this.entries.delete(name); }
  async open(name) {
    if (!this.entries.has(name)) this.entries.set(name, new Map());
    const values = this.entries.get(name);
    const key = (request) => typeof request === 'string' ? request : request.url;
    return {
      match: async (request) => values.get(key(request))?.clone(),
      put: async (request, response) => { values.set(key(request), response.clone()); },
      addAll: async (requests) => {
        // Cache.addAll commits only if all requested responses are cacheable.
        const responses = await Promise.all(requests.map((request) => this.fetch(request)));
        if (responses.some((response) => !response.ok)) throw new Error('Asset download failed');
        requests.forEach((request, index) => values.set(key(request), responses[index].clone()));
      },
    };
  }
}

function workerHarness(output, fixtureData, scope, caches = new MemoryCaches()) {
  const events = new Map();
  const requests = [];
  let offline = false;
  const failing = new Set();
  let claims = 0;
  let skips = 0;
  const fetch = async (request) => {
    requests.push(request);
    if (offline) throw new TypeError('Origin is stopped');
    const path = decodeURIComponent(new URL(request.url).pathname.slice(new URL(scope).pathname.length));
    if (failing.has(path)) return new Response('Unavailable', { status: 503 });
    return fixtureData.files.has(path) ? new Response(fixtureData.files.get(path)) : new Response('Not found', { status: 404 });
  };
  caches.fetch = fetch;
  const self = {
    registration: { scope },
    clients: { claim: async () => { claims++; } },
    skipWaiting: async () => { skips++; },
    addEventListener: (name, handler) => { events.set(name, handler); },
  };
  // Execute only our generated renderer output in this mock. The input Flutter
  // worker is parsed/fingerprinted by the finalizer and is never evaluated.
  vm.runInNewContext(output.source, { self, caches, Request, Response, URL, fetch, Map, Error });
  const lifecycle = async (name, extra = {}) => {
    const pending = [];
    events.get(name)({ ...extra, waitUntil: (promise) => pending.push(promise) });
    await Promise.all(pending);
  };
  return {
    caches, requests, failing,
    set offline(value) { offline = value; },
    get claims() { return claims; },
    get skips() { return skips; },
    install: () => lifecycle('install'),
    activate: () => lifecycle('activate'),
    message: (data, source = { url: scope }) => lifecycle('message', { data, source }),
    fetch: async (url, method = 'GET', mode = 'navigate') => {
      let result;
      events.get('fetch')({ request: { url, method, mode }, respondWith: (response) => { result = response; } });
      return result === undefined ? undefined : await result;
    },
  };
}

for (const basePath of ['/', '/fidel/']) {
  test(`all build assets support offline navigation and queries at ${basePath}`, async (t) => {
    const input = fixture(t, basePath);
    const output = generated(input);
    const scope = `https://example.test${basePath}`;
    const harness = workerHarness(output, input, scope);
    await harness.install();
    assert.equal(harness.requests.length, input.files.size);
    assert.ok(harness.requests.every((request) => request.url.startsWith(scope) && request.integrity.startsWith('sha256-')));
    assert.equal(harness.skips, 0, 'Installing must not force an active page update');
    await harness.activate();
    assert.equal(harness.claims, 1);
    harness.offline = true;
    const networkCalls = harness.requests.length;
    const index = await harness.fetch(`${scope}?smokeDatabase=fidel_smoke_fixture`);
    assert.equal(await index.text(), input.files.get('index.html').toString());
    const alias = await harness.fetch(`${scope}index.html?other=value#section`);
    assert.equal(await alias.text(), input.files.get('index.html').toString());
    const mascot = await harness.fetch(`${scope}assets/mascots/buna.webp?v=123`, 'GET', 'no-cors');
    assert.equal(await mascot.text(), 'mascot fixture');
    assert.equal(harness.requests.length, networkCalls, 'An offline hit must not contact the origin');
    const stored = [...harness.caches.entries.values()].flatMap((cache) => [...cache.keys()]);
    assert.equal(stored.length, input.files.size);
    assert.ok(stored.every((url) => !new URL(url).search));
  });
}

test('unrelated origins, scopes, methods and unknown assets are not intercepted', async (t) => {
  const input = fixture(t);
  const harness = workerHarness(generated(input), input, 'https://example.test/fidel/');
  await harness.install();
  harness.offline = true;
  for (const url of ['https://other.test/fidel/', 'https://example.test/other/', 'https://example.test/fidelity/', 'https://example.test/fidel/missing.png', 'https://example.test/fidel/assets/%2e%2e/missing.png']) {
    assert.equal(await harness.fetch(url), undefined, url);
  }
  assert.equal(await harness.fetch('https://example.test/fidel/', 'POST'), undefined);
});

test('an asset failure rejects installation and removes only the new version cache', async (t) => {
  const oldInput = fixture(t);
  const oldOutput = generated(oldInput);
  const scope = 'https://example.test/fidel/';
  const caches = new MemoryCaches();
  const old = workerHarness(oldOutput, oldInput, scope, caches);
  await old.install();
  await old.activate();
  const previousNames = await caches.keys();
  await caches.open('unrelated-application');
  const nextInput = fixture(t, '/fidel/', { 'main.dart.js': '// Updated application' });
  const next = workerHarness(generated(nextInput), nextInput, scope, caches);
  next.failing.add('assets/mascots/buna.webp');
  await assert.rejects(next.install(), /Asset download failed/);
  assert.deepEqual(await caches.keys(), [...previousNames, 'unrelated-application']);
  assert.equal(next.claims, 0);
  assert.equal(next.skips, 0);
});

test('successful activation cleans only obsolete versions at the exact scope', async (t) => {
  const caches = new MemoryCaches();
  const oldInput = fixture(t);
  const oldOutput = generated(oldInput);
  const scope = 'https://example.test/fidel/';
  const old = workerHarness(oldOutput, oldInput, scope, caches);
  await old.install();
  const oldName = (await caches.keys())[0];
  const rootInput = fixture(t, '/');
  const root = workerHarness(generated(rootInput), rootInput, 'https://example.test/', caches);
  await root.install();
  const rootName = (await caches.keys()).find((name) => name !== oldName);
  await caches.open('flutter-app-cache');
  await caches.open('unrelated-application');
  const nextInput = fixture(t, '/fidel/', { 'main.dart.js': '// New version' });
  const next = workerHarness(generated(nextInput), nextInput, scope, caches);
  await next.install();
  assert.ok((await caches.keys()).includes(oldName), 'Install leaves the active version available');
  assert.equal(next.skips, 0);
  await next.activate();
  const remaining = await caches.keys();
  assert.ok(!remaining.includes(oldName));
  assert.ok(remaining.includes(rootName));
  assert.ok(remaining.includes('flutter-app-cache'));
  assert.ok(remaining.includes('unrelated-application'));
  assert.deepEqual(caches.deleted, [oldName]);
});

test('update messages require a same-origin client inside the registration scope', async (t) => {
  const input = fixture(t);
  const harness = workerHarness(generated(input), input, 'https://example.test/fidel/');
  await harness.install();
  await harness.message('skipWaiting', { url: 'https://example.test/other/' });
  await harness.message('skipWaiting', { url: 'https://other.test/fidel/' });
  await harness.message('skipWaiting', null);
  assert.equal(harness.skips, 0);
  await harness.message('skipWaiting', { url: 'https://example.test/fidel/?smokeDatabase=example' });
  assert.equal(harness.skips, 1);
  await harness.message('downloadOffline');
  assert.equal(harness.requests.length, input.files.size * 2);
});

test('registration at an unexpected scope rejects installation', async (t) => {
  const input = fixture(t);
  const harness = workerHarness(generated(input), input, 'https://example.test/');
  await assert.rejects(harness.install(), /unexpected scope/);
  assert.deepEqual(await harness.caches.keys(), []);
});

test('output is deterministic across separate build directories', (t) => {
  const first = generated(fixture(t));
  const second = generated(fixture(t));
  assert.equal(first.revision, second.revision);
  assert.equal(first.source, second.source);
});

test('a modified or unsupported generated template is not executed or overwritten', (t) => {
  const input = fixture(t);
  const modified = `${input.source}\nthrow new Error('Generated input must never execute');`;
  writeFileSync(input.workerPath, modified);
  assert.throws(() => prepareWebOffline({ buildDirectory: input.root }), /Unsupported Flutter service-worker template/);
  assert.equal(readFileSync(input.workerPath, 'utf8'), modified);
});

test('missing, modified and unsafe resources fail before changing the worker', (t) => {
  const missing = fixture(t);
  unlinkSync(join(missing.root, 'assets/mascots/buna.webp'));
  assert.throws(() => prepareWebOffline({ buildDirectory: missing.root }), /Missing build asset/);
  assert.equal(readFileSync(missing.workerPath, 'utf8'), missing.source);
  const changed = fixture(t);
  writeFileSync(join(changed.root, 'main.dart.js'), 'Unexpected bytes');
  assert.throws(() => prepareWebOffline({ buildDirectory: changed.root }), /hash mismatch/);
  const unsafe = fixture(t);
  unsafe.resources['../outside.txt'] = 'a'.repeat(32);
  writeFileSync(unsafe.workerPath, flutterTemplate.replace('$$RESOURCES_MAP', () => JSON.stringify(unsafe.resources)).replace('$$CORE_LIST', () => JSON.stringify(core)));
  assert.throws(() => prepareWebOffline({ buildDirectory: unsafe.root }), /Invalid Flutter resource path/);
});

test('missing builds, already finalized workers and relative base paths fail closed', (t) => {
  const input = fixture(t);
  assert.throws(() => prepareWebOffline({ buildDirectory: join(input.root, 'absent') }), /Missing web build/);
  generated(input);
  assert.throws(() => prepareWebOffline({ buildDirectory: input.root }), /Unsupported Flutter worker/);
  const relative = fixture(t, './');
  assert.throws(() => prepareWebOffline({ buildDirectory: relative.root }), /Unsupported build base href/);
});

test('literal dollar sequences in asset names remain data in emitted JavaScript', async (t) => {
  const input = fixture(t, '/fidel/', { 'assets/$&.txt': 'A literal filename' });
  const harness = workerHarness(generated(input), input, 'https://example.test/fidel/');
  await harness.install();
  harness.offline = true;
  const response = await harness.fetch('https://example.test/fidel/assets/$&.txt');
  assert.equal(await response.text(), 'A literal filename');
});

test('Windows cross-drive and sibling paths cannot escape the build boundary', () => {
  assert.equal(resourcePathIsContained('C:\\build', 'C:\\build\\assets\\font.ttf', win32), true);
  assert.equal(resourcePathIsContained('C:\\build', 'D:\\outside\\font.ttf', win32), false);
  assert.equal(resourcePathIsContained('C:\\build', 'C:\\build-other\\font.ttf', win32), false);
  assert.equal(resourcePathIsContained('C:\\build', 'C:\\font.ttf', win32), false);
});
