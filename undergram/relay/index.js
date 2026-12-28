// Minigram relay: Telegram -> FCM (one receiver per device) -> APNs -> iPhone.
// Content-blind: `p` is MTProto-encrypted with the device's own notification key; the relay only forwards it.
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const Database = require('better-sqlite3');
const { PushReceiver } = require('@eneris/push-receiver');
const apn = require('@parse/node-apn');

const DIR = process.env.RELAY_DIR || '/var/lib/relay';
const CONF = JSON.parse(fs.readFileSync(path.join(DIR, 'relay.json'), 'utf8')); // firebase web config + apns key id/team
const TOPIC = 'ai.wizbook.undergram';
const PORT = Number(process.env.PORT || 8080);
const log = (...a) => console.log(new Date().toISOString(), ...a);
// one bad receiver must never take the relay down
process.on('unhandledRejection', (e) => log('unhandled', e && e.message));

const db = new Database(path.join(DIR, 'relay.db'));
db.exec(`CREATE TABLE IF NOT EXISTS devices (
  apns TEXT PRIMARY KEY, sandbox INTEGER NOT NULL, creds TEXT NOT NULL, ids TEXT NOT NULL DEFAULT '[]', created INTEGER NOT NULL)`);

const apnsKey = { key: path.join(DIR, CONF.apnsKeyFile), keyId: CONF.apnsKeyId, teamId: CONF.teamId };
const providers = {
  0: new apn.Provider({ token: apnsKey, production: true }),
  1: new apn.Provider({ token: apnsKey, production: false }),
};
const receivers = new Map(); // apns token -> PushReceiver

async function forward(apns, sandbox, p) {
  const n = new apn.Notification();
  n.topic = TOPIC;
  n.pushType = 'alert';
  n.priority = 10;
  n.mutableContent = true; // NotificationService decrypts `p` and rewrites the alert
  n.alert = { title: 'Minigram', body: 'New message' };
  n.sound = 'default';
  n.payload = { p };
  const r = await providers[sandbox].send(n, apns);
  for (const f of r.failed) {
    const reason = f.response && f.response.reason;
    log('apns failed', apns.slice(0, 8), f.status, reason);
    if (f.status === 410 || reason === 'BadDeviceToken' || reason === 'Unregistered') drop(apns);
  }
}

async function start(row) {
  const rx = new PushReceiver({ firebase: CONF.firebase, credentials: row.creds ? JSON.parse(row.creds) : undefined,
                                persistentIds: JSON.parse(row.ids || '[]') });
  rx.onCredentialsChanged(({ newCredentials }) =>
    db.prepare('UPDATE devices SET creds = ? WHERE apns = ?').run(JSON.stringify(newCredentials), row.apns));
  rx.onNotification(({ message }) => {
    db.prepare('UPDATE devices SET ids = ? WHERE apns = ?').run(JSON.stringify(rx.persistentIds.slice(-100)), row.apns);
    const p = message && message.data && message.data.p;
    if (p) forward(row.apns, row.sandbox, p).catch((e) => log('forward error', e.message));
  });
  await rx.connect();
  receivers.set(row.apns, rx);
  return rx;
}

function drop(apns) {
  const rx = receivers.get(apns);
  if (rx) rx.destroy();
  receivers.delete(apns);
  db.prepare('DELETE FROM devices WHERE apns = ?').run(apns);
  log('dropped', apns.slice(0, 8));
}

async function register(apns, sandbox) {
  if (receivers.has(apns)) return receivers.get(apns).fcmToken;
  const row = { apns, sandbox: sandbox ? 1 : 0, creds: '', ids: '[]' };
  db.prepare('INSERT OR REPLACE INTO devices (apns, sandbox, creds, ids, created) VALUES (?, ?, ?, ?, ?)')
    .run(row.apns, row.sandbox, row.creds, row.ids, Date.now());
  const live = await start(row); // connect() registers with FCM; onCredentialsChanged stores the creds
  log('registered', apns.slice(0, 8), 'sandbox', row.sandbox, 'devices', receivers.size);
  return live.fcmToken;
}

const HEX = /^[0-9a-f]{64,200}$/;
http.createServer((req, res) => {
  const reply = (code, body) => { res.writeHead(code, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(body)); };
  if (req.method === 'GET' && req.url === '/health') return reply(200, { ok: true, devices: receivers.size });
  if (req.method !== 'POST' || !['/register', '/unregister'].includes(req.url)) return reply(404, { error: 'not found' });
  let raw = '';
  req.on('data', (c) => { raw += c; if (raw.length > 4096) req.destroy(); });
  req.on('end', async () => {
    let body;
    try { body = JSON.parse(raw); } catch { return reply(400, { error: 'bad json' }); }
    const apns = String(body.apns || '').toLowerCase();
    if (!HEX.test(apns)) return reply(400, { error: 'bad apns token' });
    try {
      if (req.url === '/unregister') { drop(apns); return reply(200, { ok: true }); }
      return reply(200, { fcm: await register(apns, !!body.sandbox) });
    } catch (e) {
      log('register error', e.message);
      return reply(502, { error: 'fcm registration failed' });
    }
  });
}).listen(PORT, '127.0.0.1', async () => {
  const rows = db.prepare('SELECT * FROM devices').all();
  for (const row of rows) await start(row).catch((e) => log('start error', row.apns.slice(0, 8), e.message));
  log(`relay up on :${PORT}, ${receivers.size}/${rows.length} devices`);
});
