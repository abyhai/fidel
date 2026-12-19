// Automated smoke test for an owned headless browser and a synthetic IDB.
// Requires Node 22+ and a TEST ENTRY build from mobile/tool/browser_smoke.dart.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { once } from 'node:events';
import { existsSync } from 'node:fs';
import { mkdir, mkdtemp, readFile, realpath, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { setTimeout as pause } from 'node:timers/promises';
import { createPreviewServer } from './serve-web.mjs';
import { privacyRequest } from './privacy-network.mjs';

const options = Object.fromEntries(process.argv.slice(2).map((argument) => {
  const position = argument.indexOf('=');
  if (position === -1 || !argument.startsWith('--')) throw new Error('Use --name=value arguments.');
  return [argument.slice(2, position), argument.slice(position + 1)];
}));
const browserName = options.browser ?? 'chrome';
assert.ok(['chrome', 'edge'].includes(browserName), 'Browser must be chrome or edge.');
const buildDirectory = resolve(options.build ?? 'mobile/build/web-smoke');
const productionDirectory = resolve(options['production-build'] ?? 'mobile/build/web');
const artifactDirectory = resolve(options.artifacts ?? `mobile/build/web-smoke-artifacts/${browserName}`);
const candidates = browserName === 'edge'
  ? ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe', '/usr/bin/microsoft-edge', '/usr/bin/microsoft-edge-stable']
  : ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe', '/usr/bin/google-chrome', '/usr/bin/google-chrome-stable', '/usr/bin/chromium'];
const executable = options.executable ?? process.env.CHROME_EXECUTABLE ?? candidates.find((candidate) => existsSync(candidate));
assert.ok(executable && existsSync(executable), `No ${browserName} executable found. Use --executable=path.`);
assert.ok(existsSync(join(buildDirectory, 'main.dart.js')), 'Build the test-only smoke entry first.');
assert.ok(existsSync(join(productionDirectory, 'main.dart.js')), 'Build the standard production entry first.');
for (const directory of [buildDirectory, productionDirectory]) {
  const manifest = JSON.parse(await readFile(join(directory, 'assets/FontManifest.json'), 'utf8'));
  const fallback = manifest.filter(family => family.family === 'Roboto');
  assert.equal(fallback.length, 1, 'The engine default font must be provided locally.');
  assert.ok(fallback[0].fonts.some(font => font.asset === 'assets/fonts/Nunito.ttf'), 'The fallback must use existing unmodified Nunito.');
}
await mkdir(artifactDirectory, { recursive: true });
for (const filename of ['result.json', 'failure.json', 'failure.png']) {
  await rm(join(artifactDirectory, filename), { force: true });
}

const server = await createPreviewServer(buildDirectory);
const productionServer = await createPreviewServer(productionDirectory);
server.listen(0, '127.0.0.1');
await once(server, 'listening');
productionServer.listen(0, '127.0.0.1');
await once(productionServer, 'listening');
const port = server.address().port;
const productionAddress = `http://127.0.0.1:${productionServer.address().port}/fidel/`;
const databaseName = `fidel_smoke_${randomUUID().replaceAll('-', '_')}`;
const address = `http://127.0.0.1:${port}/fidel/?smokeDatabase=${databaseName}`;
const allowedOrigins = new Set([new URL(address).origin, new URL(productionAddress).origin]);
const externalRequests = [], writeRequests = [];
const observedAppOrigins = new Set();
const temporaryBase = await realpath(tmpdir());
const profileDirectory = await mkdtemp(join(temporaryBase, 'fidel-browser-smoke-'));
const browser = spawn(executable, [
  '--headless=new', '--no-first-run', '--no-default-browser-check',
  '--remote-debugging-address=127.0.0.1', '--remote-debugging-port=0',
  `--user-data-dir=${profileDirectory}`, '--window-size=1280,900', 'about:blank',
], { stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true });
let browserLog = '';
browser.stdout.on('data', (chunk) => { browserLog += chunk.toString(); });
browser.stderr.on('data', (chunk) => { browserLog += chunk.toString(); });
let browserExited = false;
const browserLifecycle = { pid: browser.pid, executable, profileDirectory, events: [], profileRemoved: false };
let resolveBrowserExit;
// Register once, before sending any close/kill request. A CDP reply acknowledges
// the command; only the child process exit event confirms native shutdown.
const browserExit = new Promise((resolveExit) => { resolveBrowserExit = resolveExit; });
browser.once('exit', (code, signal) => {
  browserExited = true;
  browserLifecycle.events.push({ event: 'exit', at: new Date().toISOString(), code, signal });
  resolveBrowserExit();
});
browser.once('close', (code, signal) => {
  browserLifecycle.events.push({ event: 'close', at: new Date().toISOString(), code, signal });
});
browser.on('error', (error) => {
  browserLog += `\n${error.stack ?? error.message}`;
  browserLifecycle.events.push({ event: 'error', at: new Date().toISOString(), message: error.message });
  // A failed kill must not masquerade as exit or authorize profile deletion.
  if (browser.pid === undefined) { browserExited = true; resolveBrowserExit(); }
});

async function waitForBrowserExit(milliseconds) {
  if (browserExited) return true;
  let timeout;
  try {
    return await Promise.race([
      browserExit.then(() => true),
      new Promise((resolveTimeout) => { timeout = setTimeout(() => resolveTimeout(false), milliseconds); }),
    ]);
  } finally { clearTimeout(timeout); }
}
const exceptions = [];
const mediaRequests = [];
let client;
let sessionId;
let bridgeReady = false;
let productionRenderers = [];
let browserVersion;
const documentDownloads = [];
const documentDownloadProgress = new Map();
// Flutter's semantics may live in an open shadow root (notably CanvasKit).
const deepElements = `(function collect(root = document) {
  const elements = [...root.querySelectorAll('*')];
  return elements.flatMap(element => element.shadowRoot ? [element, ...collect(element.shadowRoot)] : [element]);
})()`;

class CdpClient {
  constructor(socket) {
    this.socket = socket;
    this.nextId = 0;
    this.pending = new Map();
    socket.addEventListener('message', (event) => {
      const message = JSON.parse(String(event.data));
      if (message.id) {
        const pending = this.pending.get(message.id);
        if (!pending) return;
        clearTimeout(pending.timeout); this.pending.delete(message.id);
        if (message.error) pending.reject(new Error(JSON.stringify(message.error)));
        else pending.resolve(message.result);
      } else if (message.method === 'Browser.downloadWillBegin') {
        documentDownloads.push(message.params);
      } else if (message.method === 'Browser.downloadProgress') {
        documentDownloadProgress.set(message.params.guid, message.params.state);
      } else if (message.method === 'Runtime.exceptionThrown') {
        exceptions.push(message.params.exceptionDetails.exception?.description ?? message.params.exceptionDetails.text);
      } else if (message.method === 'Network.requestWillBeSent') {
        const url = message.params.request.url;
        const observed = privacyRequest(url, message.params.request.method, allowedOrigins);
        if (observed) {
          observedAppOrigins.add(observed.origin);
          if (observed.external) externalRequests.push(observed);
          if (observed.write) writeRequests.push(observed);
        }
        if (/\.(mp3|m4a|wav|ogg|aac)(?:[?#]|$)|\/assets\/audio\//i.test(url)) mediaRequests.push(url);
      }
    });
  }
  send(method, params = {}, session) {
    const id = ++this.nextId;
    return new Promise((resolvePromise, reject) => {
      const timeout = setTimeout(() => { this.pending.delete(id); reject(new Error(`CDP timed out: ${method}`)); }, 20000);
      this.pending.set(id, { resolve: resolvePromise, reject, timeout });
      this.socket.send(JSON.stringify({ id, method, params, ...(session ? { sessionId: session } : {}) }));
    });
  }
  close() {
    for (const pending of this.pending.values()) {
      clearTimeout(pending.timeout);
      pending.reject(new Error('Owned browser connection closed.'));
    }
    this.pending.clear();
    this.socket.close();
  }
}

async function waitFor(operation, label, milliseconds = 45000) {
  const deadline = Date.now() + milliseconds;
  let lastError;
  while (Date.now() < deadline) {
    if (browserExited) throw new Error(`Owned browser exited while waiting for ${label}.`);
    try { const result = await operation(); if (result) return result; } catch (error) { lastError = error; }
    await pause(150);
  }
  throw new Error(`Timed out waiting for ${label}.${lastError ? ` ${lastError.message}` : ''}`);
}

async function evaluate(expression) {
  // A machine-managed extension can open a tab even in a fresh owned profile.
  // Keep this attached test page visible so its frames/input are not suspended.
  await client.send('Page.bringToFront', {}, sessionId);
  const result = await client.send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }, sessionId);
  if (result.exceptionDetails) throw new Error(result.exceptionDetails.exception?.description ?? result.exceptionDetails.text);
  return result.result.value;
}

async function waitForText(text) {
  await waitFor(() => evaluate(`(document.body.innerText + '\\n' + ${deepElements}.map(element => element.getAttribute('aria-label') ?? '').join('\\n')).includes(${JSON.stringify(text)})`), `visible text: ${text}`);
}

async function unlockGrownUp() {
  const operands = await waitFor(() => evaluate(`(() => {
    const match = (document.body.innerText + '\\n' + ${deepElements}.map(e => e.getAttribute('aria-label') ?? '').join('\\n'))
      .match(/(?:Grown-ups: what is |ወላጆች፦ )(\\d+) \\+ (\\d+)/u);
    return match ? [Number(match[1]),Number(match[2])] : null;
  })()`), 'a varied grown-up challenge');
  await clickLabel(String(operands[0]+operands[1]));
}

async function clickLabel(label) {
  const rectangle = await waitFor(async () => {
    const found = await evaluate(`(async () => {
    const label = ${JSON.stringify(label)};
    const candidates = ${deepElements}.filter(element => element.matches('[flt-tappable], [role="button"], [role="tab"], button')).map(element => {
      const text = [element.getAttribute('aria-label') ?? '', element.innerText ?? '', element.getAttribute('title') ?? ''].join(' ').trim();
      const rectangle = element.getBoundingClientRect();
      return { element, text, rectangle };
    }).filter(({element, text, rectangle}) => element.getAttribute('aria-disabled') !== 'true' && rectangle.width > 0 && rectangle.height > 0 && (text === label || text.startsWith(label + ' ') || text.startsWith(label + '\\n')));
    candidates.sort((a,b) => a.rectangle.width*a.rectangle.height-b.rectangle.width*b.rectangle.height);
    if (!candidates.length) return null;
    const target = candidates[0].element;
    const initial = target.getBoundingClientRect();
    // HTML semantics nodes can scroll independently from Flutter's painted
    // surface. Only real wheel input may bring an offscreen control into view.
    const first = initial;
    await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
    if (!target.isConnected || target.getAttribute('aria-disabled') === 'true') return null;
    const box = target.getBoundingClientRect();
    if ([box.x-first.x,box.y-first.y,box.width-first.width,box.height-first.height].some(value => Math.abs(value) > 0.5)) return null;
    if (box.y + box.height/2 < 0 || box.y + box.height/2 > innerHeight) {
      return { scroll: true, x: Math.max(1,Math.min(innerWidth-1,box.x+box.width/2)), y:innerHeight/2,
        deltaY:Math.max(-500,Math.min(500,box.y+box.height/2-innerHeight/2)) };
    }
    return { x:box.x+box.width/2, y:box.y+box.height/2 };
  })()`);
    if (found?.scroll) {
      const {scroll, ...wheel} = found;
      await client.send('Input.dispatchMouseEvent', {type:'mouseWheel',...wheel,deltaX:0}, sessionId);
      return null;
    }
    return found;
  }, `click target: ${label}`);
  await client.send('Input.dispatchMouseEvent', { type: 'mousePressed', ...rectangle, button: 'left', clickCount: 1 }, sessionId);
  await client.send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...rectangle, button: 'left', clickCount: 1 }, sessionId);
}

async function revealLowerControl(label) {
  await waitFor(async () => {
    const present = await evaluate(`${deepElements}.some(element =>
      element.matches('[flt-tappable], [role="button"], button') &&
      [element.getAttribute('aria-label') ?? '', element.innerText ?? ''].some(text => text === ${JSON.stringify(label)} || text.startsWith(${JSON.stringify(label + ' ')})))`);
    if (present) return true;
    await client.send('Input.dispatchMouseEvent', {type:'mouseWheel',x:640,y:600,deltaX:0,deltaY:500},sessionId);
    return false;
  }, `reveal lower control: ${label}`);
}

async function screenshot(name) {
  const result = await client.send('Page.captureScreenshot', { format: 'png' }, sessionId);
  await writeFile(join(artifactDirectory, `${name}.png`), Buffer.from(result.data, 'base64'));
}

async function enableProductionSemantics() {
  await evaluate(`(() => {
    const placeholder = ${deepElements}.find(element => element.localName === 'flt-semantics-placeholder' || element.getAttribute('aria-label') === 'Enable accessibility');
    // Flutter deliberately places this assistive-technology control outside
    // the viewport, so activate its public DOM click rather than screen pixels.
    placeholder?.dispatchEvent(new MouseEvent('click', {bubbles:true}));
    return Boolean(placeholder);
  })()`);
}

async function ready(previousBoot) {
  await waitFor(() => evaluate(`Boolean(window.fidelSmoke?.ready && window.fidelSmoke.bootId !== ${JSON.stringify(previousBoot ?? '')})`), 'the actual Flutter smoke entry');
  bridgeReady = true;
  return evaluate('window.fidelSmoke.bootId');
}

async function inspect() { return JSON.parse(await evaluate('window.fidelSmoke.inspect()')); }

async function storedSessionCount() {
  // Read only the owned synthetic database. Never open a production database
  // or upgrade/create a schema from this acceptance harness.
  return evaluate(`(async () => {
    const name = window.fidelSmoke.databaseName;
    if (!/^fidel_smoke_[a-z0-9_]+$/.test(name)) throw new Error('Not an owned synthetic database');
    return new Promise((resolveCount, reject) => {
      const request = indexedDB.open(name);
      request.onupgradeneeded = () => { request.transaction.abort(); reject(new Error('Synthetic database must already exist')); };
      request.onerror = () => reject(request.error);
      request.onsuccess = () => {
        const database = request.result;
        if (!database.objectStoreNames.contains('learning_sessions')) { database.close(); reject(new Error('Missing evidence store')); return; }
        const transaction = database.transaction('learning_sessions', 'readonly');
        const count = transaction.objectStore('learning_sessions').count();
        transaction.oncomplete = () => { database.close(); resolveCount(count.result); };
        transaction.onabort = transaction.onerror = () => { database.close(); reject(transaction.error); };
      };
    });
  })()`);
}

async function storedSessionRecords() {
  // Read-only records from this run's explicitly owned synthetic database.
  // Comparing the original envelopes proves a switch neither rewrites completed
  // rounds nor assigns their evidence to the destination learner.
  return evaluate(`(async () => {
    const name = window.fidelSmoke.databaseName;
    if (!/^fidel_smoke_[a-z0-9_]+$/.test(name)) throw new Error('Not an owned synthetic database');
    return new Promise((resolveRecords, reject) => {
      const request = indexedDB.open(name);
      request.onupgradeneeded = () => { request.transaction.abort(); reject(new Error('Synthetic database must already exist')); };
      request.onerror = () => reject(request.error);
      request.onsuccess = () => {
        const database = request.result;
        if (!database.objectStoreNames.contains('learning_sessions')) { database.close(); reject(new Error('Missing evidence store')); return; }
        const transaction = database.transaction('learning_sessions', 'readonly');
        const records = transaction.objectStore('learning_sessions').getAll();
        transaction.oncomplete = () => { database.close(); resolveRecords(records.result.sort((a,b) => a.id.localeCompare(b.id))); };
        transaction.onabort = transaction.onerror = () => { database.close(); reject(transaction.error); };
      };
    });
  })()`);
}

function activitySummary(data, kind, learner = 'smoke-a') {
  return data.evidence[learner].activities.find(entry => entry.activity.kind === kind);
}

async function waitForAttempts(kind, attempts) {
  await waitFor(async () => activitySummary(await inspect(), kind)?.attempts === attempts,
    `${kind}: ${attempts} committed attempts`);
}

async function enabledGlyphs() {
  return evaluate(`Array.from(new Set(${deepElements}.filter(element =>
    element.matches('[role="button"], [flt-tappable], button') &&
    element.getAttribute('aria-disabled') !== 'true'
  ).map(element => (element.getAttribute('aria-label') ?? element.innerText ?? '').trim())
    .filter(text => /^[\\u1200-\\u137f]$/u.test(text))))`);
}

async function matchingTarget() {
  return waitFor(() => evaluate(`(() => {
    const elements = ${deepElements};
    const nextEnabled = elements.some(element => element.matches('[role="button"], button') &&
      element.getAttribute('aria-disabled') !== 'true' &&
      (element.getAttribute('aria-label') ?? element.innerText ?? '').trim() === 'Next');
    if (nextEnabled) return null;
    const labels = document.body.innerText + '\\n' + elements.map(element => element.getAttribute('aria-label') ?? '').join('\\n');
    const target = labels.match(/(?:^|\\n)Target letter: ([\\u1200-\\u137f])(?:$|\\n)/u);
    return target?.[1] ?? null;
  })()`), 'the current visible matching target');
}

async function playMatchingRound(kind) {
  const length = 5; // Existing preschool practice and Detective both use five.
  let attempts = 0;
  for (let index = 0; index < length; index++) {
    const target = await matchingTarget();
    if (index === 0) {
      const wrong = await waitFor(async () => (await enabledGlyphs()).find(glyph => glyph !== target), 'a visible incorrect choice');
      await clickLabel(wrong);
      await waitForAttempts(kind, ++attempts);
      await waitForText('Try again');
    }
    if (index === 1) {
      await clickLabel('Hint');
      await waitForText('Compare');
    }
    await clickLabel(target);
    await waitForAttempts(kind, ++attempts);
    if (index < length - 1) await clickLabel('Next');
  }
  await waitFor(async () => activitySummary(await inspect(), kind)?.completedSessions === 1,
    `${kind}: explicit committed completion`);
  const summary = activitySummary(await inspect(), kind);
  assert.deepEqual({ attempts: summary.attempts, incorrect: summary.incorrect,
    independentCorrect: summary.independentCorrect, assistedCorrect: summary.assistedCorrect,
    completedSessions: summary.completedSessions },
  { attempts: 6, incorrect: 1, independentCorrect: 3, assistedCorrect: 2, completedSessions: 1 });
}

async function playEvidenceActivities() {
  await clickLabel('Play'); await waitForText('Fidel Detective');
  await waitFor(() => evaluate(`${deepElements}.some(element => element.getAttribute('role') === 'radio' && (element.getAttribute('aria-label') ?? '').includes('3 choices') && element.getAttribute('aria-checked') === 'true')`), 'checked matching choice radio semantics');
  assert.deepEqual((await inspect()).evidence['smoke-a'].activities, [], 'Browsing creates no assessed evidence.');
  assert.equal(await storedSessionCount(), 0, 'Exploration and browsing must not even reserve a session.');
  await clickLabel('Let’s play');
  await playMatchingRound('detective');
  await waitForText('Great work!'); await screenshot('detective-complete');
  await clickLabel('Back to games');
  await clickLabel('My practice'); await clickLabel('Start personalized practice');
  await playMatchingRound('personalizedPractice');
  await screenshot('practice-complete'); await clickLabel('Back');

  await clickLabel('Family Train'); await waitForText('Start Family Train');
  await clickLabel('Start Family Train'); await clickLabel('Hint');
  const first = await waitFor(() => evaluate(`(() => {
    const match = (document.body.innerText + '\\n' + ${deepElements}.map(element => element.getAttribute('aria-label') ?? '').join('\\n'))
      .match(/Next letter: ([\\u1200-\\u137f])/u);
    return match?.[1] ?? null;
  })()`), 'the acknowledged Train hint');
  const wrong = (await enabledGlyphs()).find(glyph => glyph !== first);
  assert.ok(wrong, 'The Train must have an unused incorrect choice.');
  await clickLabel(wrong); await waitForAttempts('familyTrain', 1);
  for (let index = 0; index < 7; index++) {
    await clickLabel(String.fromCodePoint(first.codePointAt(0) + index));
    await waitForAttempts('familyTrain', index + 2);
    await waitForText(`${index + 1} of 7 letters placed`);
  }
  await waitForText('Train complete!'); await screenshot('train-complete');
  await clickLabel('Back'); await clickLabel('Read');
  await waitForText('Reading Academy'); await clickLabel('Build this word');
  // The first inherited illustrated word is ማር. Select an incorrect visible
  // tile, then copy both shown letters; this never claims spelling from memory.
  await clickLabel('ር'); await waitForAttempts('wordBuilder', 1);
  const beforeLanguage = await inspect();
  const languageRecords = await storedSessionRecords();
  await clickLabel('አማርኛ'); await waitForText('እንደገና ሞክር');
  await waitFor(async () => (await inspect()).preferences.language === 'am', 'saved Amharic UI language');
  const amharicState = structuredClone(beforeLanguage); amharicState.preferences.language = 'am';
  assert.deepEqual(await inspect(), amharicState, 'Changing UI language changes only its saved preference.');
  assert.deepEqual(await storedSessionRecords(), languageRecords, 'A language switch preserves every exact active/completed evidence envelope.');
  await screenshot('reading-retained-am');
  await clickLabel('English'); await waitForText('Try again');
  await waitFor(async () => (await inspect()).preferences.language === 'en', 'saved English UI language');
  assert.deepEqual(await inspect(), beforeLanguage);
  assert.deepEqual(await storedSessionRecords(), languageRecords);
  await clickLabel('ማ'); await waitForAttempts('wordBuilder', 2);
  await waitForText('1 of 2 letters placed');
  await clickLabel('ር'); await waitForAttempts('wordBuilder', 3);
  await waitFor(async () => activitySummary(await inspect(), 'wordBuilder')?.completedSessions === 1,
    'Word Builder: explicit committed completion');
  await waitForText('Build it again');
  await screenshot('word-builder-complete');

  const played = await inspect();
  const train = activitySummary(played, 'familyTrain');
  const word = activitySummary(played, 'wordBuilder');
  assert.deepEqual([train.attempts, train.incorrect, train.independentCorrect, train.assistedCorrect, train.completedSessions], [8, 1, 6, 1, 1]);
  assert.deepEqual([word.attempts, word.incorrect, word.independentCorrect, word.assistedCorrect, word.completedSessions], [3, 1, 1, 1, 1]);
  assert.equal(played.reportAttemptsA, 9, 'Only six My practice answers project onto the three inherited matching answers.');
  assert.deepEqual(played.evidence['smoke-b'].activities, [], 'The sibling receives none of the four rounds.');
  assert.equal(played.attemptsB, 1, 'The sibling legacy aggregate is preserved.');
  assert.equal(await storedSessionCount(), 4, 'Exactly four explicit starts produce four retained session envelopes.');
  await clickLabel('Family profiles'); await waitForText('Every little explorer');
  await unlockGrownUp();
  await revealLowerControl('Local data and privacy'); await clickLabel('Local data and privacy');
  await waitForText('Detailed sessions and answers expire after 90 days.');
  await screenshot('local-data');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 320, height: 740, deviceScaleFactor: 1, mobile: true }, sessionId);
  await waitForText('Local data and privacy'); await screenshot('local-data-320');
  assert.deepEqual(await inspect(), played, 'Privacy information cannot collect or change learner history.');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 900, deviceScaleFactor: 1, mobile: false }, sessionId);
  await clickLabel('Back'); await waitForText('Every little explorer');
  await revealLowerControl('Lifetime access'); await clickLabel('Lifetime access');
  await waitForText('No purchase offer is available right now.');
  await screenshot('lifetime-access');
  await clickLabel('Restore lifetime purchase');
  await waitForText('Purchase access could not be verified.');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 320, height: 740, deviceScaleFactor: 1, mobile: true }, sessionId);
  await waitForText('Lifetime access'); await screenshot('lifetime-access-320');
  assert.deepEqual(await inspect(), played, 'Unavailable parent purchase controls cannot change learner history or grant activity progress.');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 900, deviceScaleFactor: 1, mobile: false }, sessionId);
  await clickLabel('Back'); await waitForText('Every little explorer');
  await clickLabel('Learning report: Explorer 1');
  await waitForText('Recorded activities'); await waitForText('Copying visible word tiles');
  await screenshot('learning-report');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 320, height: 740, deviceScaleFactor: 1, mobile: true }, sessionId);
  await waitForText('Recorded activities'); await screenshot('learning-report-320');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 900, deviceScaleFactor: 1, mobile: false }, sessionId);
  await clickLabel('Back');
  await revealLowerControl('Teacher Academy');
  await clickLabel('Teacher Academy');
  await waitForText('No educator-approved lessons are bundled yet.');
  await waitForText('not a reading placement');
  await clickLabel('Lesson packages');
  await waitForText('Using bundled reference content.');
  await screenshot('lesson-packages');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 320, height: 740, deviceScaleFactor: 1, mobile: true }, sessionId);
  await waitForText('Lesson packages');
  await screenshot('lesson-packages-320');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 900, deviceScaleFactor: 1, mobile: false }, sessionId);
  await clickLabel('Back');
  await waitForText('No educator-approved lessons are bundled yet.');
  assert.deepEqual(await inspect(), played, 'Package controls must not fabricate or change learner history.');
  await revealLowerControl('ሀ'); await clickLabel('ሀ');
  await clickLabel('Export draft copy sheet');
  const worksheet = await waitFor(() => documentDownloads.find(item => item.suggestedFilename === 'fidel-family-1200-en.pdf'), 'the actual worksheet download');
  await waitFor(() => documentDownloadProgress.get(worksheet.guid) === 'completed', 'completed worksheet download');
  const worksheetBytes = await readFile(join(artifactDirectory, worksheet.guid));
  assert.equal(worksheetBytes.subarray(0,5).toString('ascii'), '%PDF-');
  await writeFile(join(artifactDirectory, worksheet.suggestedFilename), worksheetBytes);
  await screenshot('teacher-academy');
  assert.deepEqual(await inspect(), played, 'Teacher browsing and PDF export must not fabricate any learning.');
  await clickLabel('Back'); await waitForText('Every little explorer');
  return played;
}

try {
  const activePort = await waitFor(async () => {
    const content = await readFile(join(profileDirectory, 'DevToolsActivePort'), 'utf8');
    return content.trim().split(/\r?\n/);
  }, 'owned browser debugging endpoint', 20000);
  const socket = new WebSocket(`ws://127.0.0.1:${Number(activePort[0])}${activePort[1]}`);
  await once(socket, 'open');
  client = new CdpClient(socket);
  await client.send('Browser.setDownloadBehavior', { behavior:'allowAndName', downloadPath:artifactDirectory, eventsEnabled:true });
  browserVersion = await client.send('Browser.getVersion');
  const target = await client.send('Target.createTarget', { url: 'about:blank' });
  sessionId = (await client.send('Target.attachToTarget', { targetId: target.targetId, flatten: true })).sessionId;
  await client.send('Runtime.enable', {}, sessionId);
  await client.send('Page.enable', {}, sessionId);
  await client.send('Network.enable', {}, sessionId);
  await client.send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 900, deviceScaleFactor: 1, mobile: false }, sessionId);
  // First verify the real production entry with standard renderer selection.
  // It is served on a separate origin so its worker cannot mask the test build.
  await client.send('Page.navigate', { url: productionAddress }, sessionId);
  await waitFor(() => evaluate(`Boolean(document.querySelector('flutter-view, flt-glass-pane') && !document.getElementById('fidel-loading'))`), 'standard production first frame');
  await enableProductionSemantics();
  assert.equal(await evaluate('typeof window.fidelSmoke'), 'undefined', 'Production build must not contain the smoke bridge.');
  // This first-run flow uses the actual production UI and only the owned
  // temporary browser profile. It never enters a real child's name or photo.
  await waitForText('Which language shall we explore together?');
  await clickLabel('English');
  await screenshot('onboarding-language');
  await clickLabel('Continue');
  await waitForText('Grown-ups: what is ');
  await unlockGrownUp();
  await waitForText('No name or photo needed.');
  await screenshot('onboarding-grown-up');
  await clickLabel('Continue');
  await waitForText('Choose an age group.');
  await clickLabel('Ages 4–5');
  await screenshot('onboarding-age');
  await clickLabel('Continue');
  await waitForText('Every adventure needs a friend.');
  await clickLabel('Tera');
  await screenshot('onboarding-companion');
  await clickLabel('Let’s explore');
  await waitForText('Let’s play');
  const productionBoot = await evaluate('performance.timeOrigin');
  await client.send('Page.reload', {}, sessionId);
  await waitFor(() => evaluate(`Boolean(performance.timeOrigin !== ${JSON.stringify(productionBoot)} && document.querySelector('flutter-view, flt-glass-pane') && !document.getElementById('fidel-loading'))`), 'production hydration after full reload');
  await enableProductionSemantics();
  await waitForText('Let’s play');
  assert.equal(await evaluate('typeof window.fidelSmoke'), 'undefined', 'Production reload must not expose the smoke bridge.');
  productionRenderers = await evaluate('(window._flutter?.buildConfig?.builds ?? []).map(build => build.renderer)');
  await screenshot('production-home');
  await clickLabel('Learn'); await waitForText('Hello, letters!');
  await clickLabel('Play'); await waitForText('Fidel Detective');
  await clickLabel('Read'); await waitForText('Reading Academy');
  await clickLabel('Family profiles'); await waitForText('Every little explorer');
  await screenshot('production-family');
  await client.send('Page.navigate', { url: address }, sessionId);
  let boot = await ready();
  // Seed before inspecting Home or navigating: a fresh real app correctly
  // presents onboarding until this isolated synthetic setup is committed.
  const seeded = JSON.parse(await evaluate('window.fidelSmoke.seed()'));
  assert.deepEqual(seeded.audioBundleGate, { realGeneratedBundle: true, bundledMascotBytesRead: true, approvedRecordings: 0, validatedAudioAssets: 0 }, 'The real browser app must audit its generated bundle; absent recordings never count as playback.');
  assert.deepEqual(seeded.preferences, { activeProfileId: 'smoke-a', language: 'en', soundEnabled: false, reduceMotion: true, setupComplete: true });
  assert.deepEqual(seeded.learnerPreferences, { 'smoke-a': { profileId: 'smoke-a', companion: 'tera' }, 'smoke-b': { profileId: 'smoke-b', companion: 'anbessa' } });
  assert.equal(seeded.attemptsA, 3); assert.equal(seeded.streakA, 3); assert.equal(seeded.attemptsB, 1); assert.equal(seeded.streakB, 0);
  await waitForText('Let’s play');
  await screenshot('home-desktop');
  await clickLabel('My adventure map'); await waitForText('Today’s little quests'); await waitForText('0 earned stars');
  await screenshot('adventure-map-empty');
  assert.deepEqual(await inspect(), seeded, 'Map browsing cannot manufacture rewards, dated quests or learning evidence.');
  await clickLabel('Back');
  await waitForText('Pick your adventure!');
  await clickLabel('Learn'); await waitForText('Hello, letters!');
  await clickLabel('ሀ family, seven letters'); await waitForText('Recording coming soon');
  assert.equal(await evaluate(`${deepElements}.some(element => element.matches('[role="button"]') && (element.getAttribute('aria-label') ?? element.innerText ?? '').includes('Listen') && element.getAttribute('aria-disabled') === 'true')`), true, 'Unapproved audio must stay disabled.');
  await clickLabel('Close');
  await screenshot('learn');
  await clickLabel('Play'); await waitForText('Fidel Detective'); await screenshot('play');
  await clickLabel('Read'); await waitForText('Reading Academy'); await screenshot('read');
  const beforeStoryBrowsing = await storedSessionRecords();
  await clickLabel('Story Forest'); await waitForText('Stories are growing');
  await screenshot('story-forest');
  await clickLabel('Back to words'); await waitForText('Reading Academy');
  assert.deepEqual(await storedSessionRecords(), beforeStoryBrowsing,
    'Story Forest browsing must not manufacture a learning session or answer.');
  const fonts = await evaluate(`(async () => {await document.fonts.ready; return [...document.fonts].map(font => ({family:font.family.replace(/['"]/g,''),status:font.status}));})()`);
  assert.ok(fonts.some((font) => font.family === 'Nunito' && font.status === 'loaded'), 'Bundled Nunito must load.');
  assert.ok(fonts.some((font) => font.family === 'NotoSansEthiopic' && font.status === 'loaded'), 'Bundled Ethiopic font must load.');
  assert.ok(fonts.some((font) => font.family === 'packages/cupertino_icons/CupertinoIcons' && font.status === 'loaded'), 'Bundled Cupertino navigation icon font must load.');
  await clickLabel('Family profiles'); await waitForText('Explorer 1'); await screenshot('family');
  await clickLabel('Back');
  const played = await playEvidenceActivities();
  await client.send('Page.reload', {}, sessionId); boot = await ready(boot);
  assert.deepEqual(await inspect(), played, 'Profiles, preferences, aggregates and all four activity summaries must survive a complete browser page reload.');
  await waitForText('Let’s play');
  await clickLabel('My adventure map'); await waitForText('Today’s little quests'); await waitForText('4 earned stars');
  await waitForText('Your trail · 2 / 4 treasures');
  await screenshot('adventure-map-earned');
  assert.deepEqual(await inspect(), played, 'Opening earned treasures after restart must preserve all completion summaries exactly.');
  await clickLabel('Back');
  await waitForText('Pick your adventure!');
  const completedRecords = await storedSessionRecords();
  assert.equal(completedRecords.length, 4);
  assert.ok(completedRecords.every(record => record.recordType === 'session' &&
    record.payload.session.status === 'completed' && record.payload.completion !== null));
  await clickLabel('Play Tab 3 of 4'); await waitForText('Fidel Detective');
  await clickLabel('Let’s play');
  const fifthTarget = await matchingTarget();
  await clickLabel(fifthTarget);
  await waitForAttempts('detective', 7);
  await waitForText('Next');
  const afterAnswer = structuredClone(played);
  const expectedDetective = activitySummary(afterAnswer, 'detective');
  expectedDetective.attempts++;
  expectedDetective.independentCorrect++;
  const liveRecords = await storedSessionRecords();
  assert.equal(liveRecords.length, 5);
  const originalIds = new Set(completedRecords.map(record => record.id));
  const liveRound = liveRecords.find(record => !originalIds.has(record.id));
  assert.equal(liveRound.profileId, 'smoke-a');
  assert.equal(liveRound.payload.session.status, 'active');
  assert.equal(liveRound.payload.completion, null);
  const observed = liveRound.payload.attempts;
  assert.equal(observed.length, 1, 'The fifth round has exactly one committed answer.');
  const attempt = observed[0];
  assert.deepEqual(attempt.result, { schemaVersion: '1', correct: true, assistance: 'none' });
  assert.equal(attempt.skill, 'visualMatching');
  assert.equal(attempt.item.itemId, `fidel.glyph.u${fifthTarget.codePointAt(0).toString(16).padStart(4, '0')}`);
  const rows = afterAnswer.evidence['smoke-a'].progress;
  const index = rows.findIndex(row => row.skill === attempt.skill && row.item.itemId === attempt.item.itemId && row.item.curriculumVersion === attempt.item.curriculumVersion);
  const previous = index < 0 ? {
    schemaVersion: '1', rulesVersion: 'adaptive.provisional.1', skill: attempt.skill, item: attempt.item,
    independentCorrect: 0, assistedCorrect: 0, incorrect: 0, streak: 0, stage: 0, support: 0,
    observedMs: null, dueMs: null, reviewSession: null, supportPrompt: null,
  } : rows[index];
  const expectedProgress = structuredClone(previous);
  expectedProgress.independentCorrect++;
  expectedProgress.streak++;
  expectedProgress.support = 0;
  expectedProgress.supportPrompt = null;
  expectedProgress.observedMs = Math.max(previous.observedMs ?? 0, attempt.occurredAtMs);
  if (previous.reviewSession !== attempt.sessionId && (previous.dueMs === null || previous.dueMs <= expectedProgress.observedMs)) {
    expectedProgress.stage = Math.min(previous.stage + 1, 5);
    expectedProgress.reviewSession = attempt.sessionId;
    expectedProgress.dueMs = expectedProgress.observedMs + [1, 3, 7, 14, 30][expectedProgress.stage - 1] * 86400000;
  }
  if (index < 0) rows.push(expectedProgress); else rows[index] = expectedProgress;
  assert.deepEqual(await inspect(), afterAnswer, 'The fifth round records one independent A answer and its exact target progress, without completion or changes to other skills/learners.');
  await clickLabel('Family profiles'); await waitForText('Explorer 2');
  await clickLabel('Explorer 2');
  await waitForText('Switch explorers? Your saved answers stay. Open rounds will end.');
  assert.deepEqual(await inspect(), afterAnswer, 'Tapping a sibling cannot select it or retire the original round before inline confirmation.');
  assert.deepEqual(await storedSessionRecords(), liveRecords, 'Waiting for parent confirmation performs no evidence write.');
  await screenshot('family-switch-confirmation');
  await clickLabel('End rounds and switch');
  await waitFor(async () => (await inspect()).preferences.activeProfileId === 'smoke-b', 'the second learner selection to commit');
  await waitForText('Ages 2–3 · Playing now');
  const selected = { ...afterAnswer, preferences: { ...afterAnswer.preferences, activeProfileId: 'smoke-b' } };
  assert.deepEqual(await inspect(), selected, 'Selecting a sibling must preserve both learners’ preferences and isolated aggregates.');
  const switchedRecords = await storedSessionRecords();
  assert.equal(switchedRecords.length, 5);
  for (const original of completedRecords) {
    assert.deepEqual(switchedRecords.find(record => record.id === original.id), original, 'Switching must retain each original completed envelope exactly.');
  }
  const retiredRound = switchedRecords.find(record => record.id === liveRound.id);
  assert.equal(retiredRound.profileId, 'smoke-a');
  assert.equal(retiredRound.payload.session.learnerId, 'smoke-a');
  assert.equal(retiredRound.payload.session.status, 'abandoned');
  assert.equal(retiredRound.payload.completion, null);
  assert.deepEqual(retiredRound.payload.attempts, liveRound.payload.attempts, 'Retirement preserves the original answer exactly.');
  assert.equal(retiredRound.payload.session.revision, liveRound.payload.session.revision + 1, 'Explicit switch retirement uses one abandon receipt.');
  await screenshot('family-selected');
  await clickLabel('Back'); await waitForText('Fidel Detective');
  await waitForText('3 matches · take your time');
  // The explicit wrapper exposes mutually exclusive checked radio controls.
  assert.deepEqual(await evaluate(`${deepElements}.filter(element =>
    element.matches('[role="radio"]') &&
    element.getAttribute('aria-disabled') !== 'true' &&
    element.getBoundingClientRect().width > 0 && element.getBoundingClientRect().height > 0)
    .map(element => (element.getAttribute('aria-label') ?? '').trim()).filter(text => /^[234] choices$/.test(text)).sort()`),
  ['2 choices', '3 choices', '4 choices'], 'The reset toddler menu retains all three enabled choice controls.');
  assert.deepEqual(await evaluate(`${deepElements}.filter(element => element.getAttribute('role') === 'radio' &&
    element.getAttribute('aria-checked') === 'true').map(element => element.getAttribute('aria-label')).sort()`),
    ['2 choices'], 'Only the toddler default is checked after the learner switch.');
  await screenshot('switched-play-intro');
  await clickLabel('Read'); await waitForText('Reading Academy');
  await waitForText('Word 1: Honey');
  await waitForText('Build this word');
  assert.equal(await storedSessionCount(), 5, 'Resetting the sibling Play/Read introductions must not issue an automatic session.');
  await client.send('Page.reload', {}, sessionId); boot = await ready(boot);
  assert.deepEqual(await inspect(), selected, 'The selected sibling must remain selected after a complete reload.');
  await waitForText('Let’s play');
  await evaluate('(async () => {await navigator.serviceWorker.ready; if (!navigator.serviceWorker.controller) throw new Error("No service worker controls /fidel/"); return true;})()');
  await client.send('Network.emulateNetworkConditions', { offline: true, latency: 0, downloadThroughput: 0, uploadThroughput: 0 }, sessionId);
  // Stop the owned origin too: a service-worker request must not escape a
  // target-scoped browser emulation setting and silently fetch from the server.
  await new Promise((resolveClose) => {
    server.close(resolveClose);
    server.closeAllConnections();
  });
  await client.send('Page.reload', {}, sessionId); boot = await ready(boot);
  assert.deepEqual(await inspect(), selected, 'The selected learner, all preferences and isolated aggregates must survive an offline full reload.');
  assert.equal(await storedSessionCount(), 5, 'Four completed and one explicitly abandoned envelope survive the origin-stopped offline reload.');
  assert.deepEqual(await storedSessionRecords(), switchedRecords, 'Full and offline reloads retain every original envelope and the one explicitly retired A round.');
  await waitForText('Let’s play'); await screenshot('offline-home');
  await clickLabel('My adventure map'); await waitForText('Today’s little quests'); await waitForText('0 earned stars');
  await screenshot('offline-sibling-adventure-map');
  assert.deepEqual(await inspect(), selected, 'Offline sibling map must expose no original-learner rewards and must not change persistent data.');
  await clickLabel('Back');
  await clickLabel('Learn'); await waitForText('Hello, letters!');
  await clickLabel('Play'); await waitForText('Fidel Detective');
  await clickLabel('Read'); await waitForText('Reading Academy');
  await clickLabel('Story Forest'); await waitForText('Stories are growing');
  await screenshot('offline-story-forest');
  await clickLabel('Back to words'); await waitForText('Reading Academy');
  assert.deepEqual(await storedSessionRecords(), switchedRecords,
    'Origin-stopped offline Story Forest browsing must preserve every learning envelope.');
  await clickLabel('Family profiles'); await waitForText('Ages 2–3 · Playing now');
  server.listen(port, '127.0.0.1');
  await once(server, 'listening');
  await client.send('Network.emulateNetworkConditions', { offline: false, latency: 0, downloadThroughput: -1, uploadThroughput: -1 }, sessionId);
  await client.send('Page.reload', {}, sessionId); boot = await ready(boot);
  assert.deepEqual(await inspect(), selected, 'Reconnecting must preserve the offline journey.');
  await client.send('Emulation.setDeviceMetricsOverride', { width: 320, height: 740, deviceScaleFactor: 1, mobile: true }, sessionId);
  await client.send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-motion', value: 'reduce' }] }, sessionId);
  await waitForText('Let’s play'); await screenshot('home-320');
  assert.deepEqual(exceptions, [], 'Browser must not report uncaught JavaScript/Dart exceptions.');
  assert.deepEqual(mediaRequests, [], 'The empty approved recording catalog must make no media requests.');
  assert.deepEqual(externalRequests, [], 'Observed app targets cannot send requests to unapproved origins.');
  assert.deepEqual(writeRequests, [], 'The preview has no approved application network writes.');
  await writeFile(join(artifactDirectory, 'result.json'), JSON.stringify({ browser: browserName, browserVersion, urlPath: '/fidel/', productionEntry: { origin: productionAddress, separateFromSmokeOrigin: new URL(productionAddress).origin !== new URL(address).origin, onboarding: true, fullReload: true, navigation: true, rendererBuilds: productionRenderers, smokeBridgeAbsent: true }, testEntryRenderer: 'html', fullReload: true, preferencesPersisted: true, learnerSwitchPersisted: true, learnerSwitchRetiresOriginalRound: true, choiceChipSelectionAriaExposed: true, completedEnvelopesRetainedExactly: 4, abandonedEnvelopes: 1, fourActivitiesPlayed: true, wrongAndHintAssistance: true, skillReports: true, realAudioBundleGate: true, mediaRequests, privacyNetwork: { scope: 'observed renderer targets', origins: [...observedAppOrigins], externalRequests, writeRequests }, offlineReload: true, originStoppedDuringOffline: true, fonts, initialSyntheticData: seeded, syntheticData: selected, uncaughtExceptions: exceptions }, null, 2));
  console.log(`${browserName} smoke passed: production onboarding, four assessed activities, skill reports, real audio-bundle gate with zero approved recordings/media requests, persistence, origin-stopped offline reload and 320px rendering.`);
} catch (error) {
  if (client && sessionId) { try { await screenshot('failure'); } catch {} }
  let page;
  if (client && sessionId) {
    try { page = await evaluate(`({url:location.href,text:document.body.innerText,semantics:${deepElements}.map(element => element.getAttribute('aria-label')).filter(Boolean)})`); } catch {}
  }
  await writeFile(join(artifactDirectory, 'failure.json'), JSON.stringify({ browser: browserName, browserVersion, error: error.stack ?? error.message, uncaughtExceptions: exceptions, page }, null, 2));
  console.error(error);
  process.exitCode = 1;
} finally {
  if (bridgeReady && client && sessionId) {
    try {
      await evaluate(`(async () => { window.fidelSmoke.close(); const name = ${JSON.stringify(databaseName)}; if (!/^fidel_smoke_[a-z0-9_]+$/.test(name)) throw new Error('Invalid synthetic database'); await new Promise((resolve,reject) => { const request=indexedDB.deleteDatabase(name); request.onsuccess=resolve; request.onerror=()=>reject(request.error); request.onblocked=()=>reject(new Error('Synthetic database remains open')); }); return true; })()`);
    } catch (error) { console.error(`Synthetic database cleanup: ${error.message}`); process.exitCode = 1; }
  }
  if (client && !browserExited) {
    browserLifecycle.events.push({ event: 'close-requested', at: new Date().toISOString() });
    // Do not race the acknowledgement against native exit: it can arrive while
    // the browser is still flushing the owned profile and shutting down.
    void client.send('Browser.close').then(() => {
      browserLifecycle.events.push({ event: 'close-acknowledged', at: new Date().toISOString() });
    }).catch((error) => {
      browserLifecycle.events.push({ event: 'close-request-ended', at: new Date().toISOString(), message: error.message });
    });
    await waitForBrowserExit(5000);
  }
  client?.close();
  if (!browserExited) {
    // This ChildProcess handle identifies only the browser spawned above. Never
    // terminate by image name, discover/kill other browsers, or delete a live profile.
    const sent = browser.kill();
    browserLifecycle.events.push({ event: 'kill-requested', at: new Date().toISOString(), sent });
    await waitForBrowserExit(5000);
  }
  if (server.listening) await new Promise((resolveClose) => server.close(resolveClose));
  if (productionServer.listening) await new Promise((resolveClose) => productionServer.close(resolveClose));
  await writeFile(join(artifactDirectory, 'browser.log'), browserLog);
  browserLifecycle.exited = browserExited;
  await writeFile(join(artifactDirectory, 'teardown.json'), JSON.stringify(browserLifecycle, null, 2));
  const absoluteProfile = await realpath(profileDirectory);
  if (dirname(absoluteProfile) !== temporaryBase || !basename(absoluteProfile).startsWith('fidel-browser-smoke-')) throw new Error('Refusing to clean up a path outside the owned test profile root.');
  if (!browserExited) throw new Error('Owned browser did not exit; preserving its profile for safe cleanup.');
  await rm(absoluteProfile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  browserLifecycle.profileRemoved = true;
  await writeFile(join(artifactDirectory, 'teardown.json'), JSON.stringify(browserLifecycle, null, 2));
}
