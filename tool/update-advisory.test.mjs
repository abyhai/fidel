import assert from 'node:assert/strict';
import { once } from 'node:events';
import { readFileSync } from 'node:fs';
import { createServer, get } from 'node:http';
import test from 'node:test';
import { createUpdateNotice, observeWaitingUpdate, startUpdateAdvisory } from '../mobile/web/update_advisory.mjs';
import { observeFixtureResponse, failedInstallSettled, publishedUpdateNeedsRequest } from './browser-update-fixture.mjs';

test('historical redundant events cannot finish an active replacement install', () => {
  assert.equal(failedInstallSettled({ observed:'redundant', installing:'installing', waiting:null }), false);
  assert.equal(failedInstallSettled({ observed:'installing', installing:null, waiting:null }), false);
  assert.equal(failedInstallSettled({ observed:null, installing:null, waiting:null }), false);
  assert.equal(failedInstallSettled({ observed:'redundant', installing:null, waiting:'installed' }), false);
  assert.equal(failedInstallSettled({ observed:'redundant', installing:null, waiting:null }), true);
});

test('retry only a settled stale update that never requested published B', () => {
  const settled = { active:'activated', installing:null, waiting:null, publishedScriptRequested:false };
  assert.equal(publishedUpdateNeedsRequest(settled), true);
  assert.equal(publishedUpdateNeedsRequest({ ...settled, installing:'installing' }), false);
  assert.equal(publishedUpdateNeedsRequest({ ...settled, waiting:'installed' }), false);
  assert.equal(publishedUpdateNeedsRequest({ ...settled, active:null }), false);
  assert.equal(publishedUpdateNeedsRequest({ ...settled, publishedScriptRequested:true }), false);
});

const scope = 'https://example.test/fidel/';
const flush = async () => { await Promise.resolve(); await Promise.resolve(); await Promise.resolve(); };
class Worker extends EventTarget {
  constructor(state = 'installed') { super(); this.state = state; }
  change(state) { this.state = state; this.dispatchEvent(new Event('statechange')); }
  postMessage() { assert.fail('Advice must not message or activate workers'); }
}
class Registration extends EventTarget {
  constructor({ active = new Worker('activated'), waiting, installing, url = scope } = {}) {
    super(); Object.assign(this, { active, waiting, installing, scope: url });
  }
  update() { assert.fail('Advice must not request background updates'); }
  unregister() { assert.fail('Advice must not unregister a worker'); }
}
class Container extends EventTarget {
  constructor(registration) {
    super(); this.registration = registration; this.calls = [];
    this.ready = Promise.resolve(registration);
  }
  getRegistration(url) { this.calls.push(url); return Promise.resolve(this.registration); }
  register() { assert.fail('The pinned Flutter loader owns registration'); }
}
class Element extends EventTarget {
  constructor(tag) { super(); this.tagName = tag; this.children = []; this.attributes = {}; this.textContent = ''; }
  append(...children) { for (const child of children) { child.parent = this; this.children.push(child); } }
  remove() { if (this.parent) this.parent.children = this.parent.children.filter((child) => child !== this); }
  setAttribute(name, value) { this.attributes[name] = value; }
  find(tag) { return this.children.flatMap((child) => [child, ...child.find(tag)]).filter((child) => child.tagName === tag); }
  text() { return this.textContent + this.children.map((child) => child.text()).join(' '); }
}
const documentFixture = () => ({ baseURI: scope, body: new Element('body'), createElement: (tag) => new Element(tag) });

test('fixture response settles exactly once when normal finish is followed by close', { timeout: 5000 }, async (context) => {
  const outcomes = []; let pending = 1; let resolveClosed;
  const closed = new Promise((resolve) => { resolveClosed = resolve; });
  const server = createServer((_request, response) => {
    observeFixtureResponse(response, (outcome) => { outcomes.push(outcome); pending--; });
    response.once('close', resolveClosed);
    response.end('Complete');
  });
  server.listen(0, '127.0.0.1'); await once(server, 'listening');
  context.after(async () => {
    const stopped = new Promise((resolve) => server.close(resolve));
    server.closeAllConnections(); await stopped;
  });
  const request = get(`http://127.0.0.1:${server.address().port}/`);
  const [response] = await once(request, 'response');
  response.resume(); await once(response, 'end'); await closed;
  assert.deepEqual(outcomes, ['finished']); assert.equal(pending, 0);
});

test('fixture response settles when the client aborts before finish', { timeout: 5000 }, async (context) => {
  const outcomes = []; let pending = 1; let finished = false; let resolveClosed;
  const closed = new Promise((resolve) => { resolveClosed = resolve; });
  const server = createServer((_request, response) => {
    observeFixtureResponse(response, (outcome) => { outcomes.push(outcome); pending--; });
    response.once('finish', () => { finished = true; });
    response.once('close', resolveClosed);
    response.writeHead(200, { 'Content-Type': 'text/plain' });
    response.write('Incomplete response');
  });
  server.listen(0, '127.0.0.1'); await once(server, 'listening');
  context.after(async () => {
    const stopped = new Promise((resolve) => server.close(resolve));
    server.closeAllConnections(); await stopped;
  });
  const request = get(`http://127.0.0.1:${server.address().port}/`);
  const [response] = await once(request, 'response');
  await once(response, 'data'); response.destroy(); await closed;
  assert.equal(finished, false); assert.deepEqual(outcomes, ['aborted']); assert.equal(pending, 0);
});

test('already-waiting update is discovered at the exact app scope', async () => {
  const worker = new Worker(); const registration = new Registration({ waiting: worker });
  const serviceWorker = new Container(registration); const seen = [];
  const dispose = observeWaitingUpdate({ serviceWorker, scopeUrl: scope, onWaiting: (value) => seen.push(value) });
  await flush();
  assert.ok(seen.includes(worker)); assert.deepEqual(serviceWorker.calls, [scope]);
  assert.equal(registration.active.state, 'activated'); assert.equal(worker.state, 'installed');
  dispose();
});

test('updatefound watches installation, including a late waiting-slot assignment', async () => {
  const registration = new Registration(); const serviceWorker = new Container(registration); const seen = [];
  const dispose = observeWaitingUpdate({ serviceWorker, scopeUrl: scope, onWaiting: (value) => seen.push(value) });
  await flush();
  const worker = new Worker('installing'); registration.installing = worker;
  registration.dispatchEvent(new Event('updatefound'));
  worker.change('installed'); registration.waiting = worker; registration.installing = null;
  await flush(); assert.equal(seen.at(-1), worker);
  registration.waiting = null; worker.change('activated'); await flush();
  assert.equal(seen.at(-1), null); dispose();
});

test('a first installation is not described as a pending update', async () => {
  const registration = new Registration({ active: null, waiting: new Worker() }); const seen = [];
  const dispose = observeWaitingUpdate({ serviceWorker: new Container(registration), scopeUrl: scope, onWaiting: (value) => seen.push(value) });
  await flush(); assert.ok(seen.every((value) => value === null)); dispose();
});

test('a redundant or failed installation leaves active A untouched and shows no false update', async () => {
  const active = new Worker('activated'); const installing = new Worker('installing');
  const registration = new Registration({ active, installing }); const seen = [];
  const dispose = observeWaitingUpdate({ serviceWorker: new Container(registration), scopeUrl: scope, onWaiting: (value) => seen.push(value) });
  await flush(); installing.change('redundant'); registration.installing = null; await flush();
  assert.equal(registration.active, active); assert.equal(active.state, 'activated');
  assert.ok(seen.every((value) => value === null)); dispose();
});

test('a first registration created after observation is covered by ready', async () => {
  const serviceWorker = new Container(); let ready;
  serviceWorker.ready = new Promise((resolve) => { ready = resolve; }); const seen = [];
  const dispose = observeWaitingUpdate({ serviceWorker, scopeUrl: scope, onWaiting: (value) => seen.push(value) });
  await flush(); assert.deepEqual(seen, []);
  const registration = new Registration(); ready(registration); await flush();
  const worker = new Worker(); registration.waiting = worker;
  registration.dispatchEvent(new Event('updatefound')); await flush();
  assert.equal(seen.at(-1), worker); dispose();
});

test('unavailable, rejected or indefinitely pending registration never blocks startup', async () => {
  const document = documentFixture();
  assert.equal(typeof startUpdateAdvisory({ document, navigator: {} }), 'function');
  const serviceWorker = new Container();
  serviceWorker.getRegistration = () => Promise.reject(new Error('Unavailable'));
  serviceWorker.ready = Promise.reject(new Error('Offline'));
  const dispose = startUpdateAdvisory({ document, navigator: { serviceWorker } });
  assert.equal(typeof dispose, 'function'); await flush(); assert.deepEqual(document.body.children, []); dispose();
  serviceWorker.getRegistration = () => { throw new Error('Unavailable'); };
  serviceWorker.ready = new Promise(() => {});
  const disposePending = startUpdateAdvisory({ document, navigator: { serviceWorker } });
  assert.equal(typeof disposePending, 'function'); disposePending();
});

test('a parent-scope or unrelated registration cannot show a Fidel update', async () => {
  for (const url of ['https://example.test/', 'https://other.test/fidel/', 'https://example.test/fidelity/']) {
    const seen = []; const registration = new Registration({ url, waiting: new Worker() });
    const dispose = observeWaitingUpdate({ serviceWorker: new Container(registration), scopeUrl: scope, onWaiting: (value) => seen.push(value) });
    await flush(); assert.deepEqual(seen, []); dispose();
  }
});

test('a denied ready getter does not throw or interfere with startup', async () => {
  const document = documentFixture(); const serviceWorker = new Container();
  Object.defineProperty(serviceWorker, 'ready', { get() { throw new Error('SecurityError: denied'); } });
  const dispose = startUpdateAdvisory({ document, navigator: { serviceWorker } });
  assert.equal(typeof dispose, 'function'); await flush();
  assert.deepEqual(document.body.children, []); dispose();
});

test('controllerchange only rediscovers state; no worker message, update or reload occurs', async () => {
  const worker = new Worker(); const registration = new Registration({ waiting: worker });
  const serviceWorker = new Container(registration); const document = documentFixture();
  const dispose = startUpdateAdvisory({ document, navigator: { serviceWorker } });
  await flush(); assert.equal(document.body.children.length, 1);
  registration.waiting = null; serviceWorker.dispatchEvent(new Event('controllerchange')); await flush();
  assert.deepEqual(document.body.children, []); assert.equal(worker.state, 'installed');
  dispose();
});

test('the compact bilingual notice is nonmodal, explicit about all tabs and has an accessible dismissal', () => {
  const document = documentFixture(); const notice = createUpdateNotice(document);
  notice.show(new Worker()); const panel = document.body.children[0];
  assert.equal(panel.attributes.role, 'region'); assert.equal(panel.attributes['aria-modal'], undefined);
  assert.match(panel.text(), /Finish this activity/); assert.match(panel.text(), /close ALL Fidel tabs/);
  assert.match(panel.text(), /reopen Fidel/); assert.doesNotMatch(panel.text(), /reload|Update now/i);
  assert.ok(panel.find('span').some((node) => node.lang === 'am'));
  assert.ok(panel.find('p').some((node) => node.lang === 'am' && node.text().includes('ሁሉንም')));
  const button = panel.find('button')[0]; assert.match(button.attributes['aria-label'], /Dismiss/);
  button.dispatchEvent(new Event('click')); assert.deepEqual(document.body.children, []);
});

test('dismissal persists for the same waiting worker and permits a different later update', () => {
  const document = documentFixture(); const notice = createUpdateNotice(document); const first = new Worker();
  notice.show(first); document.body.children[0].find('button')[0].dispatchEvent(new Event('click'));
  notice.show(null); notice.show(first); assert.deepEqual(document.body.children, []);
  notice.show(new Worker()); assert.equal(document.body.children.length, 1); notice.dispose();
  assert.deepEqual(document.body.children, []);
});

test('disposal removes observers and ignores late registration promises', async () => {
  const registration = new Registration({ waiting: new Worker() }); const serviceWorker = new Container(registration);
  const document = documentFixture(); const dispose = startUpdateAdvisory({ document, navigator: { serviceWorker } });
  dispose(); await flush(); registration.dispatchEvent(new Event('updatefound'));
  serviceWorker.dispatchEvent(new Event('controllerchange')); await flush();
  assert.deepEqual(document.body.children, []); assert.equal(serviceWorker.calls.length, 1);
});

test('the shipped advisory contains no activation, navigation, cache or database operations', () => {
  const source = readFileSync(new URL('../mobile/web/update_advisory.mjs', import.meta.url), 'utf8');
  assert.doesNotMatch(source, /skipWaiting|postMessage|location\s*\.|indexedDB|localStorage|sessionStorage|caches\s*\.|\.reload\s*\(/);
  const index = readFileSync(new URL('../mobile/web/index.html', import.meta.url), 'utf8');
  assert.match(index, /<script type="module" src="update_advisory\.mjs"><\/script>/);
  assert.match(index, /<link rel="stylesheet" href="update_advisory\.css">/);
  const bootstrap = readFileSync(new URL('../mobile/web/flutter_bootstrap.js', import.meta.url), 'utf8');
  assert.match(bootstrap, /serviceWorkerVersion: \{\{flutter_service_worker_version\}\}/);
});
