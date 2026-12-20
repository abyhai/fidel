// Local-only launcher for the finalized, packaged production Flutter build.
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { createPreviewServer } from './serve-web.mjs';

const port = 4872;
const host = '127.0.0.1';
const address = `http://${host}:${port}/fidel/`;

try {
  const server = await createPreviewServer(fileURLToPath(new URL('./web/', import.meta.url)));
  server.on('error', (error) => {
    console.error(`Fidel Kids could not start: ${error.message}`);
    console.error('Close any existing preview server before trying again.');
    process.exitCode = 1;
  });
  server.listen(port, host, () => {
    console.log(`Fidel Kids is ready: ${address}`);
    console.log('Keep this window open. Press Ctrl+C when you finish.');
    console.log('Use demonstration learners only. Learning data remains in this browser.');
    // Open only after this exact server successfully binds the loopback port.
    if (process.platform === 'win32') {
      const browser = spawn('explorer.exe', [address], {
        detached: true, stdio: 'ignore', windowsHide: true,
      });
      browser.on('error', () => console.log(`Open ${address} in Chrome or Edge.`));
      browser.unref();
    }
  });
  for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => server.close());
} catch (error) {
  console.error(`Fidel Kids could not start: ${error.message}`);
  process.exitCode = 1;
}
