import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import vm from 'node:vm';

test('engine fallback requests remain within each deployment origin and base path', async () => {
  const source = await readFile('mobile/web/flutter_bootstrap.js', 'utf8');
  const functionSource = source.match(/function fidelEngineConfig\(baseUri\) \{[\s\S]*?\n\}/)?.[0];
  assert.ok(functionSource);
  const context = { URL };
  vm.runInNewContext(`${functionSource}; this.configure=fidelEngineConfig;`, context);
  for (const base of ['https://example.test/fidel/', 'http://127.0.0.1:5000/', 'https://example.test/fidel/index.html?learner=PRIVATE']) {
    const config = context.configure(base);
    const result = new URL(config.fontFallbackBaseUrl);
    assert.equal(result.origin, new URL(base).origin);
    assert.ok(result.pathname.endsWith('/assets/font_fallbacks/'));
    assert.equal(result.search, '');
    assert.equal(config.useColorEmoji, false);
  }
  assert.ok(source.includes('initializeEngine(fidelEngineConfig(document.baseURI))'));
});
test('implicit engine fallback is supplied by unmodified existing Nunito', async () => {
  const pubspec = await readFile('mobile/pubspec.yaml', 'utf8');
  assert.match(pubspec, /- family: Roboto\s+fonts:\s+- asset: assets\/fonts\/Nunito\.ttf/);
  assert.match(pubspec, /- family: Nunito/);
  assert.match(pubspec, /- family: NotoSansEthiopic/);
});
test('document policy blocks third-party connections and fonts', async () => {
  const html = await readFile('mobile/web/index.html', 'utf8');
  const policy = html.match(/http-equiv="Content-Security-Policy" content="([^"]+)"/)?.[1];
  assert.ok(policy);
  assert.match(policy, /connect-src 'self'(?:;|$)/);
  assert.match(policy, /font-src 'self' data:(?:;|$)/);
  assert.match(policy, /object-src 'none'(?:;|$)/);
  assert.ok(!policy.includes('https:') && !policy.includes('http:') && !policy.includes('*'));
});
