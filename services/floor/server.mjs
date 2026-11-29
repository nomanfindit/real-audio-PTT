// SPDX-License-Identifier: Apache-2.0
import http from 'node:http';
import { randomBytes, randomUUID } from 'node:crypto';
import { readFileSync, writeFileSync, renameSync, mkdirSync, createReadStream, statSync } from 'node:fs';
import { resolve, extname } from 'node:path';
import { AccessToken, RoomServiceClient, TrackSource } from 'livekit-server-sdk';
import { Floor } from './floor.mjs';

const port = Number(process.env.PORT || 8080);
const host = process.env.HOST || '127.0.0.1';
const rtcUrl = process.env.LIVEKIT_URL || 'ws://127.0.0.1:7880';
const apiKey = process.env.LIVEKIT_API_KEY || 'devkey';
const apiSecret = process.env.LIVEKIT_API_SECRET || 'secret';
const room = 'call10-lab';
const rtc = new RoomServiceClient(rtcUrl.replace(/^ws/, 'http'), apiKey, apiSecret);
const stateDir = resolve(import.meta.dirname, '.state');
mkdirSync(stateDir, { recursive: true });
let epoch = 0;
try { epoch = JSON.parse(readFileSync(resolve(stateDir, 'epoch.json'), 'utf8')).epoch; }
catch (e) { if (e.code !== 'ENOENT') throw e; }
const sessions = new Map();
const floor = new Floor({
  nextEpoch: () => {
    const next = ++epoch;
    const tmp = resolve(stateDir, 'epoch.tmp');
    writeFileSync(tmp, JSON.stringify({ epoch: next }));
    renameSync(tmp, resolve(stateDir, 'epoch.json'));
    return next;
  },
  permission: async (identity, enabled) => {
    try {
      await rtc.updateParticipant(room, identity, { permission: {
        canSubscribe: true, canPublish: enabled, canPublishData: false,
        canPublishSources: enabled ? [TrackSource.MICROPHONE] : [],
      } });
    } catch (e) {
      // Participant-not-found is safe only for revocation.
      if (!enabled && (e.code === 'not_found' || e.status === 404)) return;
      throw e;
    }
  },
});
// On process restart remove old sessions, invalidating refreshed publish grants.
// This is a development room owned exclusively by this service.
await rtc.createRoom({ name: room, emptyTimeout: 600 });
for (const participant of await rtc.listParticipants(room)) await rtc.removeParticipant(room, participant.identity);
let lastExpiryError = '', expiryPending = false;
setInterval(() => {
  if (expiryPending) return;
  expiryPending = true;
  floor.expire().catch((e) => {
    if (lastExpiryError !== e.message) console.error('Floor expiry blocked:', lastExpiryError = e.message);
  }).finally(() => { expiryPending = false; });
}, 100).unref();
const webRoot = resolve(import.meta.dirname, '../../apps/reference_ptt/build/web');
function send(res, status, body) {
  res.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(body));
}
async function body(req) {
  let raw = '';
  for await (const chunk of req) {
    raw += chunk;
    if (raw.length > 16384) throw Object.assign(new Error('Request too large'), { status: 413 });
  }
  return raw ? JSON.parse(raw) : {};
}
const types = { '.html': 'text/html', '.js': 'application/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.css': 'text/css', '.png': 'image/png', '.ttf': 'font/ttf' };
const server = http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url, `http://${req.headers.host}`);
    if (url.pathname === '/api/health') return send(res, 200, { mode: 'local-development', room, livekit: rtcUrl });
    // Same-origin browser API. Remote deployments need TLS and real enrollment.
    if (req.headers.origin && req.headers.origin !== `http://${req.headers.host}` && req.headers.origin !== `https://${req.headers.host}`) return send(res, 403, { error: 'Origin denied' });
    if (url.pathname === '/api/session' && req.method === 'POST') {
      const identity = `operator-${randomUUID().slice(0, 8)}`;
      const bearer = randomBytes(32).toString('hex');
      const expires = Date.now() + 30 * 60 * 1000;
      sessions.set(bearer, { identity, expires });
      const token = new AccessToken(apiKey, apiSecret, { identity, ttl: '10m' });
      token.addGrant({ roomJoin: true, room, canSubscribe: true, canPublish: false, canPublishData: false });
      return send(res, 200, { token: await token.toJwt(), bearer, identity, room, url: process.env.LIVEKIT_PUBLIC_URL || rtcUrl });
    }
    if (url.pathname.startsWith('/api/floor')) {
      const session = sessions.get(req.headers.authorization?.replace(/^Bearer /, ''));
      if (!session || session.expires <= Date.now()) return send(res, 401, { error: 'Session expired; reconnect' });
      if (req.method !== 'POST') return send(res, 405, { error: 'POST required' });
      const input = await body(req);
      if (url.pathname === '/api/floor/acquire') {
        if (typeof input.requestId !== 'string' || input.requestId.length > 100 || !input.requestId.length) return send(res, 400, { error: 'requestId required' });
        const budget = input.budgetMs ?? 1000;
        if (!Number.isInteger(budget) || budget < 50 || budget > 5000) return send(res, 400, { error: 'budgetMs must be an integer from 50 to 5000' });
        return send(res, 200, await floor.acquire(session.identity, input.requestId, budget));
      }
      if (url.pathname === '/api/floor/release') {
        await floor.release(session.identity, input.epoch);
        return send(res, 200, { released: true });
      }
      return send(res, 404, { error: 'Unknown API' });
    }
    if (url.pathname.startsWith('/api/')) return send(res, 404, { error: 'Unknown API' });
    if (req.method !== 'GET') return send(res, 405, { error: 'GET required' });
    const path = resolve(webRoot, '.' + decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname));
    if (!path.startsWith(webRoot + '/')) return send(res, 403, { error: 'Forbidden' });
    if (!statSync(path).isFile()) return send(res, 404, { error: 'Not found' });
    res.writeHead(200, { 'Content-Type': types[extname(path)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
    createReadStream(path).pipe(res);
  } catch (e) {
    const status = e.status || (e.code === 'ENOENT' ? 404 : 503);
    send(res, status, { error: status === 503 ? 'LiveKit operation failed; inspect server logs' : e.message });
    if (status === 503) console.error(e.message);
  }
});
server.listen(port, host, () => console.log(`Call10 lab http://${host}:${port} → ${rtcUrl}`));
