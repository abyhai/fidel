// Two-version lifecycle acceptance, using only owned headless browser profiles.
// This deliberately tests minimal pages + actual finalized worker, not Flutter.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { once } from 'node:events';
import { existsSync } from 'node:fs';
import { mkdir, mkdtemp, readFile, realpath, rm, writeFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { setTimeout as pause } from 'node:timers/promises';
import { createBrowserUpdateFixture, observeFixtureResponse, failedInstallSettled, publishedUpdateNeedsRequest } from './browser-update-fixture.mjs';
import { createPreviewServer } from './serve-web.mjs';

const options = Object.fromEntries(process.argv.slice(2).map((argument) => {
  const position = argument.indexOf('=');
  if (!argument.startsWith('--') || position < 0) throw new Error('Use --name=value arguments');
  return [argument.slice(2, position), argument.slice(position + 1)];
}));
const browserName = options.browser ?? 'chrome';
assert.ok(['chrome', 'edge'].includes(browserName));
const candidates = browserName === 'edge'
  ? ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe', '/usr/bin/microsoft-edge', '/usr/bin/microsoft-edge-stable']
  : ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe', '/usr/bin/google-chrome', '/usr/bin/google-chrome-stable', '/usr/bin/chromium'];
const executable = options.executable ?? candidates.find((candidate) => existsSync(candidate));
assert.ok(executable && existsSync(executable), `No ${browserName} executable found`);
const artifacts = resolve(options.artifacts ?? `mobile/build/browser-update-artifacts/${browserName}`);
await mkdir(artifacts, { recursive: true });
// These are fixed artifact filenames; no recursive cleanup of user paths.
for (const name of ['result.json', 'failure.json']) await rm(join(artifacts, name), { force: true });
const temporaryBase = await realpath(tmpdir());
const temporaryRoot = await mkdtemp(join(temporaryBase, 'fidel-update-fixture-'));
const profile = join(temporaryRoot, 'profile');
await mkdir(profile);
const builds = Object.fromEntries(['A', 'B', 'failed'].map((version) => [version, createBrowserUpdateFixture(join(temporaryRoot, version), version, { legacyUrl: options.legacy === 'true' })]));
const previewServers = Object.fromEntries(await Promise.all(Object.entries(builds).map(async ([version, build]) => [version, await createPreviewServer(build.directory)])));
let serving = 'A';
let publishedScriptRequested = false;
const serverRequests = [];
let pendingResponses = 0;
let lastResponseAt = 0;
const server = createServer((request, response) => {
  const url = new URL(request.url, 'http://localhost');
  const version = serving;
  if (version === 'B' && url.pathname === '/fidel/flutter_service_worker.js') publishedScriptRequested = true;
  pendingResponses++;
  observeFixtureResponse(response, (outcome) => {
    pendingResponses--; lastResponseAt = Date.now();
    serverRequests.push({ version, path: url.pathname, status: response.statusCode, outcome });
  });
  if (url.pathname === '/observer.html') {
    response.writeHead(200, { 'Content-Type': 'text/html', 'Cache-Control': 'no-store' }).end('<!doctype html><title>Owned update observer outside Fidel scope</title>');
    return;
  }
  if (serving === 'failed' && url.pathname === '/fidel/unavailable-fixture.txt') { response.writeHead(503).end(); return; }
  // Use the real preview handler, including MIME/nosniff/path checks. These
  // unlistened Server instances only supply their request handlers.
  previewServers[serving].emit('request', request, response);
});
server.listen(0, '127.0.0.1'); await once(server, 'listening');
const origin = `http://127.0.0.1:${server.address().port}`;
const database = `fidel_update_fixture_${randomUUID().replaceAll('-', '_')}`;
const address = `${origin}/fidel/?database=${database}`;
async function stopOrigin() {
  const closing = new Promise((resolveClose) => server.close(resolveClose));
  // Only this fixture server's connections: simulate the origin really stopping.
  server.closeAllConnections();
  await closing;
}
const browser = spawn(executable, ['--headless=new', '--no-first-run', '--no-default-browser-check', '--remote-debugging-address=127.0.0.1', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--window-size=1000,800', 'about:blank'], { stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true });
let browserLog = ''; let exited = false; let resolveExit;
const exit = new Promise((resolvePromise) => { resolveExit = resolvePromise; });
const teardown = { pid: browser.pid, profile, events: [], profileRemoved: false };
browser.stdout.on('data', (chunk) => { browserLog += chunk; });
browser.stderr.on('data', (chunk) => { browserLog += chunk; });
browser.once('exit', (code, signal) => { exited = true; teardown.events.push({ event: 'exit', code, signal }); resolveExit(); });
browser.on('error', (error) => {
  browserLog += `\n${error.stack ?? error.message}`; teardown.events.push({ event: 'error', message: error.message });
  if (browser.pid === undefined) { exited = true; resolveExit(); }
});
async function waitForExit(milliseconds) {
  if (exited) return;
  let timer;
  try { await Promise.race([exit, new Promise((resolvePromise) => { timer = setTimeout(resolvePromise, milliseconds); })]); }
  finally { clearTimeout(timer); }
}
class Cdp {
  constructor(socket) {
    this.socket = socket; this.next = 0; this.pending = new Map();
    socket.addEventListener('message', (event) => {
      const message = JSON.parse(String(event.data)); const pending = this.pending.get(message.id);
      if (message.method === 'ServiceWorker.workerErrorReported') workerErrors.push(message.params);
      if (!pending) return;
      clearTimeout(pending.timer); this.pending.delete(message.id);
      if (message.error) pending.reject(new Error(JSON.stringify(message.error))); else pending.resolve(message.result);
    });
  }
  send(method, params = {}, sessionId) {
    return new Promise((resolvePromise, reject) => {
      const id = ++this.next;
      const timer = setTimeout(() => { this.pending.delete(id); reject(new Error(`CDP timeout: ${method}`)); }, 15000);
      this.pending.set(id, { resolve: resolvePromise, reject, timer });
      try { this.socket.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) })); }
      catch (error) { clearTimeout(timer); this.pending.delete(id); reject(error); }
    });
  }
  close() {
    for (const pending of this.pending.values()) { clearTimeout(pending.timer); pending.reject(new Error('Owned test connection closed')); }
    this.pending.clear(); this.socket.close();
  }
}
let cdp;
const pages = [];
const workerErrors = [];
async function waitFor(operation, label, milliseconds = 20000) {
  const deadline = Date.now() + milliseconds; let lastError;
  while (Date.now() < deadline) {
    if (exited) throw new Error(`Owned browser exited: ${label}`);
    try { const value = await operation(); if (value) return value; } catch (error) { lastError = error; }
    await pause(100);
  }
  throw new Error(`Timed out: ${label}${lastError ? ` (${lastError.message})` : ''}`);
}
async function evaluate(page, expression) {
  await cdp.send('Page.bringToFront', {}, page.session);
  const result = await cdp.send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }, page.session);
  if (result.exceptionDetails) throw new Error(result.exceptionDetails.exception?.description ?? result.exceptionDetails.text);
  return result.result.value;
}
async function openPage(url) {
  const { targetId } = await cdp.send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await cdp.send('Target.attachToTarget', { targetId, flatten: true });
  const page = { targetId, session: sessionId };
  pages.push(page);
  await cdp.send('Page.enable', {}, sessionId); await cdp.send('Runtime.enable', {}, sessionId);
  await cdp.send('Page.navigate', { url }, sessionId);
  return page;
}
const fixtureReady = (page) => waitFor(() => evaluate(page, 'window.fixtureError ? (()=>{throw new Error(window.fixtureError)})() : !!window.updateFixture'), 'fixture app ready');
const snapshot = (page) => evaluate(page, '(async()=>({version:window.updateFixture.version,schema:window.updateFixture.schema,steps:window.updateFixture.steps,boot:window.fixtureBoot,saved:await window.updateFixture.read()}))()');
const cacheNames = (page) => evaluate(page, 'caches.keys()');
const hasRevision = (names, revision) => names.some((name) => name.endsWith(`:${revision}`));
async function screenshot(page, name) {
  const { data } = await cdp.send('Page.captureScreenshot', { format: 'png' }, page.session);
  await writeFile(join(artifacts, `${name}.png`), Buffer.from(data, 'base64'));
}
let observer;
try {
  console.log(`${browserName}: opening isolated fixture A`);
  const connection = await waitFor(async () => {
    const lines = (await readFile(join(profile, 'DevToolsActivePort'), 'utf8')).trim().split(/\r?\n/);
    const port = Number(lines[0]);
    if (!Number.isInteger(port) || port <= 0 || !lines[1].startsWith('/devtools/browser/')) return null;
    return `ws://127.0.0.1:${port}${lines[1]}`;
  }, 'owned browser debugging endpoint');
  const socket = new WebSocket(connection); await once(socket, 'open'); cdp = new Cdp(socket);
  const browserVersion = await cdp.send('Browser.getVersion');
  observer = await openPage(`${origin}/observer.html`);
  await cdp.send('ServiceWorker.enable', {}, observer.session);
  await waitFor(() => evaluate(observer, 'location.pathname === "/observer.html"'), 'unscoped observer ready');
  const first = await openPage(address); await fixtureReady(first);
  await waitFor(() => evaluate(first, '!!navigator.serviceWorker.controller'), 'A controller');
  const initial = await snapshot(first);
  assert.equal(initial.version, 'A'); assert.equal(initial.schema, 1); assert.equal(initial.saved.attempts, 3);
  await evaluate(first, 'window.updateFixture.advance()');
  const second = await openPage(address); await fixtureReady(second);
  for (const page of [first, second]) {
    await evaluate(page, '(async()=>{await window.fixtureRegistration;await navigator.serviceWorker.ready;})()');
    await waitFor(() => evaluate(page, '(async()=>{const reg=await window.fixtureRegistration;return reg.active?.state === "activated" && !reg.installing && !reg.waiting;})()'), 'A registration settled');
  }
  await waitFor(() => pendingResponses === 0 && Date.now() - lastResponseAt >= 250, 'A registration responses settled');
  const firstBefore = await snapshot(first); const secondBefore = await snapshot(second);
  assert.equal(firstBefore.steps, 2); assert.equal(secondBefore.saved.attempts, 4);

  serving = 'failed';
  console.log(`${browserName}: testing failed installation`);
  await evaluate(first, '(async()=>{const reg=await window.fixtureRegistration;window.fixtureFailedWorker=null;reg.addEventListener("updatefound",()=>{window.fixtureFailedWorker=reg.installing;},{once:true});await reg.update();})()');
  await waitFor(async () => failedInstallSettled(await evaluate(first, '(async()=>{const reg=await window.fixtureRegistration;return {observed:window.fixtureFailedWorker?.state ?? null,installing:reg.installing?.state ?? null,waiting:reg.waiting?.state ?? null};})()')), 'the observed failed update is redundant and registration is settled');
  assert.equal(await evaluate(first, '!!document.getElementById("fidel-update-advisory")'), false);
  assert.equal(hasRevision(await cacheNames(observer), builds.A.revision), true);
  assert.equal(hasRevision(await cacheNames(observer), builds.failed.revision), false);
  assert.deepEqual(await snapshot(first), firstBefore, 'Failed install must leave active A, its round and saved data untouched');
  // A rejected Cache.addAll can leave sibling HTTP requests finishing. Keep the
  // fixture deployment stable until those responses settle before serving B.
  await waitFor(() => pendingResponses === 0 && Date.now() - lastResponseAt >= 250, 'failed deployment responses settled');

  serving = 'B';
  console.log(`${browserName}: testing waiting B with two active A tabs`);
  await evaluate(first, '(async()=>{const reg=await window.fixtureRegistration;await reg.update();})()');
  // Explicit update() can join an automatic update that fetched the failed
  // deployment just before publication. Wait for it to retire; request B only
  // if no B script was requested. A genuine B install failure is not retried.
  await waitFor(async () => {
    const state = await evaluate(first, '(async()=>{const reg=await window.fixtureRegistration;return {active:reg.active?.state ?? null,installing:reg.installing?.state ?? null,waiting:reg.waiting?.state ?? null};})()');
    if (state.waiting === 'installed') return true;
    if (publishedUpdateNeedsRequest({ ...state, publishedScriptRequested })) {
      console.log(`${browserName}: requesting published B after stale failed check`);
      await evaluate(first, '(async()=>{const reg=await window.fixtureRegistration;await reg.update();})()');
    }
    return false;
  }, 'published B worker installed');
  assert.equal(publishedScriptRequested, true, 'The browser must request the published B worker');
  const waitingCaches = await cacheNames(observer);
  assert.equal(hasRevision(waitingCaches, builds.B.revision), true);
  assert.equal(hasRevision(waitingCaches, builds.failed.revision), false);
  assert.equal(hasRevision(waitingCaches, builds.A.revision), true);
  for (const [index, page] of [first, second].entries()) {
    await waitFor(() => evaluate(page, '!!document.getElementById("fidel-update-advisory")'), `B update notice in tab ${index + 1}`);
    assert.equal(await evaluate(page, '(async()=>{const reg=await window.fixtureRegistration;return reg.waiting?.state})()'), 'installed');
  }
  assert.deepEqual(await snapshot(first), firstBefore, 'Waiting B must not reload or alter A');
  assert.deepEqual(await snapshot(second), secondBefore, 'Another active A tab must remain unchanged');
  await evaluate(first, 'document.querySelector("#fidel-update-advisory details").open=true');
  const notice = await evaluate(first, 'document.getElementById("fidel-update-advisory").innerText');
  assert.match(notice, /close ALL Fidel tabs/); assert.match(notice, /ሁሉንም/);
  await screenshot(first, 'update-ready');
  await cdp.send('Emulation.setDeviceMetricsOverride', { width: 320, height: 740, deviceScaleFactor: 1, mobile: false }, first.session);
  await cdp.send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-motion', value: 'reduce' }] }, first.session);
  const geometry = await evaluate(first, `(()=>{const panel=document.getElementById('fidel-update-advisory');const box=panel.getBoundingClientRect();const button=panel.querySelector('button').getBoundingClientRect();return {left:box.left,right:box.right,width:innerWidth,buttonWidth:button.width,buttonHeight:button.height,animation:getComputedStyle(panel).animationName,focused:panel.contains(document.activeElement)}})()`);
  assert.ok(geometry.left >= 0 && geometry.right <= geometry.width, 'Notice must fit a 320px viewport');
  assert.ok(geometry.buttonWidth >= 44 && geometry.buttonHeight >= 44, 'Dismissal remains a 44px touch target');
  assert.equal(geometry.animation, 'none'); assert.equal(geometry.focused, false, 'Advisory must not steal focus');
  await screenshot(first, 'update-ready-320');
  await evaluate(first, 'document.querySelector(".fidel-update-dismiss").click()');
  assert.equal(await evaluate(first, '!!document.getElementById("fidel-update-advisory")'), false);
  assert.equal(await evaluate(second, '!!document.getElementById("fidel-update-advisory")'), true);
  await evaluate(second, 'window.updateFixture.advance()');
  assert.equal((await snapshot(second)).steps, 2, 'Advice leaves the existing round interactive');
  assert.equal((await snapshot(first)).saved.attempts, 5);
  await cdp.send('Target.closeTarget', { targetId: first.targetId });
  assert.equal((await snapshot(second)).version, 'A');
  assert.equal(await evaluate(second, '(async()=>!!(await window.fixtureRegistration).waiting)()'), true, 'One remaining Fidel tab keeps B waiting');
  await cdp.send('Target.closeTarget', { targetId: second.targetId });
  console.log(`${browserName}: waiting for natural activation after both Fidel tabs close`);
  await waitFor(async () => {
    const names = await cacheNames(observer);
    return !hasRevision(names, builds.A.revision) && hasRevision(names, builds.B.revision)
      && await evaluate(observer, '(async()=>{const reg=await navigator.serviceWorker.getRegistration("/fidel/");return reg?.active?.state==="activated"&&!reg.waiting})()');
  }, 'natural activation after all scoped tabs close');
  const next = await openPage(address); await fixtureReady(next);
  console.log(`${browserName}: adopted B; verifying migration and offline reload`);
  const adopted = await snapshot(next);
  assert.equal(adopted.version, 'B'); assert.equal(adopted.schema, 2);
  assert.deepEqual(adopted.saved, { id: 'synthetic_learner', attempts: 5, preferences: { sound: false, language: 'en' } });
  assert.equal(await evaluate(next, '!!document.getElementById("fidel-update-advisory")'), false);
  // New bootstrap tokens must not produce a duplicate waiting B.
  await pause(1500);
  await evaluate(next, '(async()=>{const reg=await window.fixtureRegistration;await reg.update();})()');
  await pause(1500);
  assert.equal(await evaluate(next, '(async()=>!!(await window.fixtureRegistration).waiting)()'), false);
  await cdp.send('Page.reload', {}, next.session); await fixtureReady(next);
  await pause(1500);
  assert.equal(await evaluate(next, '(async()=>!!(await window.fixtureRegistration).waiting)()'), false);
  await stopOrigin();
  const oldBoot = adopted.boot;
  await cdp.send('Page.reload', {}, next.session); await fixtureReady(next);
  const offline = await snapshot(next);
  assert.notEqual(offline.boot, oldBoot); assert.equal(offline.version, 'B'); assert.equal(offline.schema, 2);
  assert.deepEqual(offline.saved, adopted.saved);
  await screenshot(next, 'offline-adopted');
  // Delete only the explicitly guarded synthetic fixture database after closing it.
  await evaluate(next, `(async()=>{window.updateFixture.close();const name=${JSON.stringify(database)};if(!/^fidel_update_fixture_[a-z0-9_]+$/.test(name))throw new Error('Unsafe fixture DB');await new Promise((resolve,reject)=>{const r=indexedDB.deleteDatabase(name);r.onsuccess=resolve;r.onerror=()=>reject(r.error);r.onblocked=()=>reject(new Error('Fixture DB blocked'));});})()`);
  await writeFile(join(artifacts, 'result.json'), JSON.stringify({ browser: browserName, browserVersion, basePath: '/fidel/', fixtureOnly: true, flutterEngineTested: false, twoScopedTabs: true, failedInstallPreservesA: true, waitingPreservesActiveRound: true, adviceDismissal: true, narrow320ReducedMotion: true, noFocusSteal: true, lastTabNaturalActivation: true, schemaMigration: 'synthetic IndexedDB 1 -> 2', savedDataPreserved: true, originStoppedOfflineReload: true, revisions: Object.fromEntries(Object.entries(builds).map(([name, build]) => [name, build.revision])) }, null, 2));
  console.log(`${browserName}: failed install preserves A; B waits for both scoped tabs, then naturally activates, preserves synthetic data and reloads offline.`);
} catch (error) {
  process.exitCode = 1;
  const pageStates = [];
  for (const page of pages) {
    try {
      pageStates.push(await evaluate(page, `(async()=>{const reg=await navigator.serviceWorker.getRegistration('/fidel/');return {url:location.href,body:document.body.innerText,fixtureError:window.fixtureError,installStates:window.fixtureInstallStates,active:reg?.active?.state,installing:reg?.installing?.state,waiting:reg?.waiting?.state,resources:performance.getEntriesByType('resource').map(entry=>({name:entry.name,status:entry.responseStatus}))}})()`));
    } catch (diagnosticError) { pageStates.push({ error: diagnosticError.message }); }
  }
  await writeFile(join(artifacts, 'failure.json'), JSON.stringify({ error: error.stack ?? error.message, serving, publishedScriptRequested, pageStates, serverRequests, workerErrors }, null, 2));
  console.error(error);
} finally {
  if (cdp && !exited) { void cdp.send('Browser.close').catch(() => {}); await waitForExit(5000); }
  cdp?.close();
  if (!exited) { teardown.events.push({ event: 'kill-requested', sent: browser.kill() }); await waitForExit(5000); }
  if (server.listening) await stopOrigin();
  await writeFile(join(artifacts, 'browser.log'), browserLog);
  await writeFile(join(artifacts, 'server-requests.json'), JSON.stringify(serverRequests, null, 2));
  teardown.exited = exited;
  await writeFile(join(artifacts, 'teardown.json'), JSON.stringify(teardown, null, 2));
  const target = await realpath(temporaryRoot);
  if (dirname(target) !== temporaryBase || !basename(target).startsWith('fidel-update-fixture-')) throw new Error('Unsafe fixture cleanup target');
  if (!exited) throw new Error('Owned browser still running; fixture/profile preserved');
  await rm(target, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  teardown.profileRemoved = true;
  await writeFile(join(artifacts, 'teardown.json'), JSON.stringify(teardown, null, 2));
}
