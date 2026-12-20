// Isolated browser-test pages, not application code or learning evidence.
import { createHash } from 'node:crypto';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { prepareWebOffline } from './prepare-web-offline.mjs';

// A historical redundant event does not mean the current update finished.
// The real browser must have retired the specifically observed failed worker
// and have no replacement install/waiting worker before cache assertions.
export function failedInstallSettled({ observed, installing, waiting }) {
  return observed === 'redundant' && installing === null && waiting === null;
}

// A browser-triggered check may have fetched the broken script just before
// publication. Request B after that install retires, but never retry an
// installation that actually received B: its failure must fail acceptance.
export function publishedUpdateNeedsRequest({ active, installing, waiting, publishedScriptRequested }) {
  return active === 'activated' && installing === null && waiting === null && !publishedScriptRequested;
}

// Cache.addAll may cancel sibling requests after one response fails. A cancelled
// ServerResponse closes without finishing, but must still leave the pending set.
export function observeFixtureResponse(response, onSettled) {
  let settled = false;
  const settle = (outcome) => {
    if (settled) return;
    settled = true;
    response.off('finish', finished);
    response.off('close', closed);
    onSettled(outcome);
  };
  const finished = () => settle('finished');
  const closed = () => settle(response.writableFinished ? 'finished' : 'aborted');
  response.once('finish', finished);
  response.once('close', closed);
}

export function createBrowserUpdateFixture(directory, version, { legacyUrl = false } = {}) {
  if (!['A', 'B', 'failed'].includes(version)) throw new Error('Unknown fixture version');
  const reference = readFileSync(new URL('./flutter-service-worker-3.27.template.txt', import.meta.url), 'utf8').replaceAll('\r\n', '\n');
  const template = reference.slice(reference.indexOf('// END_REFERENCE_HEADER\n') + '// END_REFERENCE_HEADER\n'.length).trimEnd();
  const shippedBootstrap = readFileSync(new URL('../mobile/web/flutter_bootstrap.js', import.meta.url), 'utf8');
  const registration = legacyUrl && version === 'A' ? "'flutter_service_worker.js?v=1001'"
    : legacyUrl ? 'settings.serviceWorkerSettings.serviceWorkerUrl' : "'flutter_service_worker.js'";
  const loaderStub = `const _flutter={loader:{load:settings=>{window.fixtureInstallStates=[];window.fixtureRegistration=navigator.serviceWorker.register(${registration}).then(reg=>{reg.addEventListener('updatefound',()=>{const worker=reg.installing;worker?.addEventListener('statechange',()=>window.fixtureInstallStates.push(worker.state));});return reg;});return window.fixtureRegistration;}}};`;
  const fixtureBootstrap = shippedBootstrap.replace('{{flutter_js}}', loaderStub).replace('{{flutter_build_config}}', '').replace('{{flutter_service_worker_version}}', JSON.stringify(version === 'A' ? '1001' : '2002'));
  const files = new Map(Object.entries({
    'index.html': `<!doctype html><html lang="en"><head><meta charset="utf-8"><base href="/fidel/"><title>Update fixture ${version}</title><link rel="stylesheet" href="update_advisory.css"></head><body><h1>Isolated update fixture ${version}</h1><p>Active fixture round</p><script src="flutter_bootstrap.js"></script><script src="main.dart.js"></script><script type="module" src="update_advisory.mjs"></script></body></html>`,
    'flutter.js': '// No Flutter engine is used by this isolated lifecycle fixture.',
    'flutter_bootstrap.js': fixtureBootstrap,
    'main.dart.js': fixtureApplication(version),
    'assets/AssetManifest.bin.json': '{}',
    'assets/FontManifest.json': '[]',
    'update_advisory.mjs': readFileSync(new URL('../mobile/web/update_advisory.mjs', import.meta.url)),
    'update_advisory.css': readFileSync(new URL('../mobile/web/update_advisory.css', import.meta.url)),
    ...(version === 'failed' ? { 'unavailable-fixture.txt': 'Intentionally unavailable during the failed-install test.' } : {}),
  }).map(([path, bytes]) => [path, Buffer.from(bytes)]));
  mkdirSync(directory, { recursive: true });
  for (const [path, bytes] of files) {
    mkdirSync(dirname(join(directory, path)), { recursive: true });
    writeFileSync(join(directory, path), bytes);
  }
  const resources = Object.fromEntries([...files].map(([path, bytes]) => [path, createHash('md5').update(bytes).digest('hex')]));
  resources['/'] = resources['index.html'];
  const core = ['main.dart.js', 'index.html', 'flutter_bootstrap.js', 'assets/AssetManifest.bin.json', 'assets/FontManifest.json'];
  writeFileSync(join(directory, 'flutter_service_worker.js'), template.replace('$$RESOURCES_MAP', () => JSON.stringify(resources)).replace('$$CORE_LIST', () => JSON.stringify(core)));
  const result = prepareWebOffline({ buildDirectory: directory });
  return { directory, version, revision: result.revision };
}

function fixtureApplication(version) {
  return `// Synthetic fixture only; no production application or child data.
window.fixtureBoot=crypto.randomUUID();
(async()=>{
const name=new URL(location.href).searchParams.get('database');
if(!/^fidel_update_fixture_[a-z0-9_]+$/.test(name??''))throw new Error('Unsafe fixture database name');
const database=await new Promise((resolve,reject)=>{const r=indexedDB.open(name,${version === 'B' ? 2 : 1});r.onupgradeneeded=()=>{if(!r.result.objectStoreNames.contains('records'))r.result.createObjectStore('records',{keyPath:'id'});if(${version === 'B'}&&!r.result.objectStoreNames.contains('migration_marker'))r.result.createObjectStore('migration_marker');};r.onsuccess=()=>resolve(r.result);r.onerror=()=>reject(r.error);});
database.onversionchange=()=>database.close();
function transaction(mode,change){return new Promise((resolve,reject)=>{const tx=database.transaction('records',mode);const store=tx.objectStore('records');let value;const r=store.get('synthetic_learner');r.onsuccess=()=>{value=change(r.result,store);};tx.oncomplete=()=>resolve(value);tx.onabort=()=>reject(tx.error??new Error('Fixture transaction aborted'));});}
await transaction('readwrite',(saved,store)=>{if(!saved)store.put({id:'synthetic_learner',attempts:3,preferences:{sound:false,language:'en'}});});
window.updateFixture={version:${JSON.stringify(version)},schema:database.version,steps:1,read:()=>transaction('readonly',saved=>saved),advance:async()=>{await transaction('readwrite',(saved,store)=>store.put({...saved,attempts:saved.attempts+1}));window.updateFixture.steps++;},close:()=>database.close()};
})().catch(error=>{window.fixtureError=error.name+': '+error.message;});`;
}
