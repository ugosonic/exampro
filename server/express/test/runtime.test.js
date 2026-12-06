import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { generateKeyPairSync } from 'node:crypto';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

test('database timeouts do not crash the API or its reminder scheduler', { timeout: 40000 }, async (t) => {
  // Accept TCP connections but never answer the PostgreSQL handshake.
  const sockets = new Set();
  const database = net.createServer((socket) => {
    sockets.add(socket);
    socket.on('close', () => sockets.delete(socket));
  });
  database.listen(0, '127.0.0.1');
  await once(database, 'listening');
  const portProbe = net.createServer();
  portProbe.listen(0, '127.0.0.1');
  await once(portProbe, 'listening');
  const port = portProbe.address().port;
  await new Promise((resolve) => portProbe.close(resolve));
  const uploads = await mkdtemp(path.join(os.tmpdir(), 'citizentest-test-'));
  // Initialize Firebase with a generated test credential; no messages are sent.
  const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const firebaseCredential = JSON.stringify({
    project_id: 'citizentest-test',
    client_email: 'test@citizentest-test.iam.gserviceaccount.com',
    private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }),
  });
  const child = spawn(process.execPath, [fileURLToPath(new URL('../index.js', import.meta.url))], {
    env: {
      ...process.env,
      PORT: String(port),
      DATABASE_URL: `postgres://test:test@127.0.0.1:${database.address().port}/test`,
      DB_SOCKET_PATH: '',
      JWT_SECRET: 'test-only-secret-with-at-least-32-characters',
      FCM_SERVICE_ACCOUNT_FILE: '',
      FCM_SERVICE_ACCOUNT_JSON: firebaseCredential,
      REMINDER_SCHEDULER_ENABLED: '1',
      REMINDER_SCHEDULER_POLL_MS: '15000',
      UPLOAD_DIR: uploads,
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let logs = '';
  child.stdout.on('data', (chunk) => { logs += chunk; });
  child.stderr.on('data', (chunk) => { logs += chunk; });
  t.after(async () => {
    child.kill();
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => database.close(resolve));
    await rm(uploads, { recursive: true, force: true });
  });
  for (let attempt = 0; !logs.includes('API listening') && attempt < 100; attempt++) {
    assert.equal(child.exitCode, null, logs);
    await delay(100);
  }
  assert.match(logs, /API listening/);
  assert.match(logs, /\[fcm\] initialized/);
  const base = `http://127.0.0.1:${port}`;
  const version = await fetch(`${base}/sync/version`, { signal: AbortSignal.timeout(10000) });
  assert.equal(version.status, 503);
  assert.deepEqual(await version.json(), { error: 'db_unavailable' });
  assert.equal((await fetch(`${base}/sync/user-progress`)).status, 401);
  assert.equal((await fetch(`${base}/payments/checkout`, { method: 'POST' })).status, 404);
  // Check a later tick too: the failure must reset the scheduler's running flag.
  await delay(17000);
  assert.equal(child.exitCode, null, logs);
  assert.ok(logs.split('scheduler tick failed').length >= 3, logs);
  const config = await fetch(`${base}/config`);
  assert.equal(config.status, 200);
  const settings = await config.json();
  assert.equal(settings.force_update, false);
  assert.equal(settings.upgrade_disabled, true);
});
