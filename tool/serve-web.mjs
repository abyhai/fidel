// Loopback-only development server for the reviewed Flutter browser build.
import { createServer } from 'node:http';
import { readFile, realpath, stat } from 'node:fs/promises';
import { extname, join, resolve, sep } from 'node:path';
import { pathToFileURL } from 'node:url';

const contentTypes = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8',
  '.json': 'application/json', '.wasm': 'application/wasm',
  '.png': 'image/png', '.webp': 'image/webp', '.svg': 'image/svg+xml',
  '.ttf': 'font/ttf', '.otf': 'font/otf', '.bin': 'application/octet-stream',
};

export async function createPreviewServer(directory) {
  const buildRoot = await realpath(resolve(directory));
  if (!(await stat(join(buildRoot, 'main.dart.js'))).isFile()) {
    throw new Error('Build the Flutter browser app first.');
  }
  return createServer(async (request, response) => {
    if (!['GET', 'HEAD'].includes(request.method)) {
      response.writeHead(405, { Allow: 'GET, HEAD' }).end();
      return;
    }
    let pathname;
    try { pathname = decodeURIComponent(new URL(request.url, 'http://localhost').pathname); }
    catch { response.writeHead(400).end(); return; }
    if (pathname === '/') {
      response.writeHead(302, { Location: '/fidel/' }).end();
      return;
    }
    if (!pathname.startsWith('/fidel/')) { response.writeHead(404).end(); return; }
    try {
      const requested = resolve(buildRoot, pathname.slice('/fidel/'.length) || 'index.html');
      if (!requested.startsWith(`${buildRoot}${sep}`)) { response.writeHead(403).end(); return; }
      const filename = await realpath(requested);
      if (!filename.startsWith(`${buildRoot}${sep}`)) { response.writeHead(403).end(); return; }
      const bytes = await readFile(filename);
      response.writeHead(200, {
        'Content-Type': contentTypes[extname(filename)] ?? 'application/octet-stream',
        'Content-Length': bytes.length, 'Cache-Control': 'no-cache',
        'X-Content-Type-Options': 'nosniff',
      });
      response.end(request.method === 'HEAD' ? undefined : bytes);
    } catch { response.writeHead(404).end(); }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const port = Number(process.argv[2] ?? 4872);
  if (!Number.isInteger(port) || port < 1024 || port > 65535) throw new Error('Use a port between 1024 and 65535.');
  const server = await createPreviewServer(process.argv[3] ?? 'mobile/build/web');
  server.on('error', (error) => { console.error(error.message); process.exitCode = 1; });
  server.listen(port, '127.0.0.1', () => console.log(`Fidel development preview: http://127.0.0.1:${port}/fidel/`));
  for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => server.close());
}
