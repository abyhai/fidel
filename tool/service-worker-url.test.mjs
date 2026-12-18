import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../mobile/web/flutter_bootstrap.js', import.meta.url), 'utf8');
const canonical = 'https://example.test/fidel/flutter_service_worker.js';
function bootstrap({ navigator = {}, baseURI = 'https://example.test/fidel/', load, navigatorGetter } = {}) {
  let settings;
  let failures = 0;
  const context = {
    URL, document: { baseURI }, navigator,
    window: { fidelLoadFailed: () => { failures++; } },
    _flutter: { loader: { load: (value) => { settings = value; return load?.(value) ?? Promise.resolve(); } } },
  };
  if (navigatorGetter) Object.defineProperty(context, 'navigator', { get: navigatorGetter });
  runInNewContext(source.replace('{{flutter_js}}', '').replace('{{flutter_build_config}}', '')
    .replace('{{flutter_service_worker_version}}', '"2002"'), context);
  return { context, settings, failures: () => failures };
}

test('shipped classic bootstrap passes a canonical URL and retained version to the pinned loader', async () => {
  const actual = bootstrap();
  assert.equal(actual.settings.serviceWorkerSettings.serviceWorkerUrl, canonical);
  assert.equal(actual.settings.serviceWorkerSettings.serviceWorkerVersion, '2002');
  assert.equal(typeof actual.settings.onEntrypointLoaded, 'function');
  let engine = 0, app = 0;
  await actual.settings.onEntrypointLoaded({ initializeEngine: async () => {
    engine++; return { runApp: async () => { app++; } };
  } });
  assert.equal(engine, 1); assert.equal(app, 1); assert.equal(actual.failures(), 0);
});

test('the shipped selector preserves canonical and numeric legacy URLs without interpreting tokens', () => {
  const select = bootstrap().context.fidelSelectWorkerUrl;
  for (const suffix of ['', '?v=0', '?v=1001', '?v=0001', '?v=999999999999999999999999999999']) {
    assert.equal(select(canonical, canonical + suffix), canonical + suffix);
  }
});

test('foreign origins, scopes, credentials, fragments and noncanonical URL spellings fall back', () => {
  const select = bootstrap().context.fidelSelectWorkerUrl;
  for (const candidate of [
    'http://example.test/fidel/flutter_service_worker.js?v=1001',
    'https://other.test/fidel/flutter_service_worker.js?v=1001',
    'https://example.test:444/fidel/flutter_service_worker.js?v=1001',
    'https://example.test/flutter_service_worker.js?v=1001',
    'https://example.test/fidelity/flutter_service_worker.js?v=1001',
    'https://example.test/fidel/sub/flutter_service_worker.js?v=1001',
    'https://example.test/fidel/a/../flutter_service_worker.js?v=1001',
    'https://example.test/fidel/%66lutter_service_worker.js?v=1001',
    'https://user:pass@example.test/fidel/flutter_service_worker.js?v=1001',
    'https://@example.test/fidel/flutter_service_worker.js?v=1001',
    canonical + '#', canonical + '#fragment', canonical + '?v=1001#',
    '//example.test/fidel/flutter_service_worker.js?v=1001',
    'flutter_service_worker.js?v=1001', ' ' + canonical, canonical + '\n',
  ]) assert.equal(select(canonical, candidate), canonical, candidate);
});

test('only one literal ASCII numeric v parameter is accepted', () => {
  const select = bootstrap().context.fidelSelectWorkerUrl;
  for (const suffix of ['?', '?v=', '?v=-1', '?v=+1', '?v=1.0', '?v=١', '?v=%31', '?%76=1',
    '?V=1', '?version=1', '?v=1&v=2', '?v=1&x=2', '?x=2&v=1', '?v=1?', '?v=1\n']) {
    assert.equal(select(canonical, canonical + suffix), canonical, suffix);
  }
  for (const value of [undefined, null, 1001, {}, new String(canonical), Symbol('url')]) {
    assert.equal(select(canonical, value), canonical);
  }
});

test('the existing controller URL wins over the new loader token on every boot', () => {
  const actual = bootstrap({ navigator: { serviceWorker: { controller: { scriptURL: canonical + '?v=1001' } } } });
  assert.equal(actual.settings.serviceWorkerSettings.serviceWorkerUrl, canonical + '?v=1001');
  assert.equal(actual.settings.serviceWorkerSettings.serviceWorkerVersion, '2002');
  assert.equal(bootstrap({ baseURI: 'https://example.test/' }).settings.serviceWorkerSettings.serviceWorkerUrl,
    'https://example.test/flutter_service_worker.js');
});

test('missing or denied controller access cannot stop the classic loader', () => {
  const denied = () => { throw new Error('Privacy policy denied access'); };
  const deniedProperty = (name) => Object.defineProperty({}, name, { get: denied });
  for (const navigator of [{}, { serviceWorker: null }, { serviceWorker: {} },
    { serviceWorker: { controller: null } }, deniedProperty('serviceWorker'),
    { serviceWorker: deniedProperty('controller') },
    { serviceWorker: { controller: deniedProperty('scriptURL') } }]) {
    assert.equal(bootstrap({ navigator }).settings.serviceWorkerSettings.serviceWorkerUrl, canonical);
  }
  assert.equal(bootstrap({ navigatorGetter: denied }).settings.serviceWorkerSettings.serviceWorkerUrl, canonical);
});

test('entrypoint initialization errors retain the shipped visible error callback and rejection', async () => {
  const actual = bootstrap();
  const failure = new Error('Synthetic engine failure');
  await assert.rejects(actual.settings.onEntrypointLoaded({ initializeEngine: async () => { throw failure; } }),
    error => error === failure);
  assert.equal(actual.failures(), 1);
});

test('loader rejection retains the shipped visible error callback and rejection', async () => {
  // The actual catch attaches synchronously. Observe its returned rejection so
  // the test does not create an unhandled-rejection side effect.
  const failure = new Error('Synthetic loader failure');
  let caught;
  const actual = bootstrap({ load: () => ({ catch: handler => { caught = handler; } }) });
  assert.throws(() => caught(failure), error => error === failure);
  assert.equal(actual.failures(), 1);
});
