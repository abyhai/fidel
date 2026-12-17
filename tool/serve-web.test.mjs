import assert from 'node:assert/strict';
import { once } from 'node:events';
import { mkdtemp, mkdir, realpath, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { basename, dirname, join } from 'node:path';
import test from 'node:test';
import { createPreviewServer } from './serve-web.mjs';

test('preview serves only build assets at /fidel/, including offline worker MIME', async () => {
  const temporaryRoot = await realpath(tmpdir());
  const fixture = await mkdtemp(join(temporaryRoot, 'fidel-server-test-'));
  let server;
  try {
    const build = join(fixture, 'build');
    await mkdir(build);
    for (const name of ['main.dart.js', 'index.html', 'flutter_service_worker.js', 'update_advisory.mjs', 'update_advisory.css']) await writeFile(join(build, name), name);
    await writeFile(join(fixture, 'private.txt'), 'outside build');
    server = await createPreviewServer(build);
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    const origin = `http://127.0.0.1:${server.address().port}`;
    const home = await fetch(`${origin}/fidel/?example=1`);
    assert.equal(await home.text(), 'index.html');
    assert.equal(home.headers.get('x-content-type-options'), 'nosniff');
    assert.match(home.headers.get('content-type'), /^text\/html/);
    const worker = await fetch(`${origin}/fidel/flutter_service_worker.js`);
    assert.match(worker.headers.get('content-type'), /^text\/javascript/);
    assert.equal(worker.headers.get('cache-control'), 'no-cache');
    const advisory = await fetch(`${origin}/fidel/update_advisory.mjs`);
    assert.match(advisory.headers.get('content-type'), /^text\/javascript/);
    assert.equal(advisory.headers.get('x-content-type-options'), 'nosniff');
    const styles = await fetch(`${origin}/fidel/update_advisory.css`);
    assert.match(styles.headers.get('content-type'), /^text\/css/);
    assert.equal((await fetch(`${origin}/`, { redirect: 'manual' })).headers.get('location'), '/fidel/');
    assert.equal((await fetch(`${origin}/fidel/main.dart.js`, { method: 'HEAD' })).headers.get('content-length'), String('main.dart.js'.length));
    assert.equal((await fetch(`${origin}/fidel/`, { method: 'POST' })).status, 405);
    assert.equal((await fetch(`${origin}/private.txt`)).status, 404);
    assert.equal((await fetch(`${origin}/fidel/%2e%2e%2fprivate.txt`)).status, 403);
    assert.equal((await fetch(`${origin}/fidel/missing.html`)).status, 404);
    assert.equal((await fetch(`${origin}/fidel/%E0%A4%A`)).status, 400);
  } finally {
    if (server) { server.closeAllConnections(); await new Promise((done) => server.close(done)); }
    const absolute = await realpath(fixture);
    assert.equal(dirname(absolute), temporaryRoot);
    assert.ok(basename(absolute).startsWith('fidel-server-test-'));
    await rm(absolute, { recursive: true });
  }
});
