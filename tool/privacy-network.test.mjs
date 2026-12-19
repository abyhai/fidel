import test from 'node:test';
import assert from 'node:assert/strict';
import { privacyRequest } from './privacy-network.mjs';
const origins = new Set(['http://127.0.0.1:5000']);
test('asset reads stay local and evidence excludes paths/query/payloads', () => {
  assert.deepEqual(privacyRequest('http://127.0.0.1:5000/fidel/?learner=PRIVATE', 'get', origins),
    { origin: 'http://127.0.0.1:5000', method: 'GET', external: false, write: false });
});
test('external origins, writes, sockets and malformed URLs cannot disappear', () => {
  assert.equal(privacyRequest('https://example.com/collect?token=PRIVATE', 'GET', origins).external, true);
  assert.equal(privacyRequest('http://127.0.0.1:5000/collect', 'POST', origins).write, true);
  assert.equal(privacyRequest('ws://127.0.0.1:5000/', 'GET', origins).external, true);
  assert.equal(privacyRequest('not a URL', 'POST', origins).external, true);
});
test('inline data/blob/about URLs do not imply off-device transmission', () => {
  for (const url of ['data:image/png;base64,AAAA', 'blob:http://127.0.0.1:5000/a', 'about:blank'])
    assert.equal(privacyRequest(url, 'GET', origins), null);
});
