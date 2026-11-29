// SPDX-License-Identifier: Apache-2.0
import { chromium } from 'playwright';
import { build } from 'esbuild';
import assert from 'node:assert/strict';
import { mkdirSync, writeFileSync } from 'node:fs';
const base = process.env.LAB_URL || 'http://127.0.0.1:8090';
const bundle = await build({ stdin: { contents: `import * as LK from 'livekit-client'; window.LK=LK;`, resolveDir: import.meta.dirname + '/..' }, bundle: true, write: false, format: 'iife' });
const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream', '--autoplay-policy=no-user-gesture-required'] });
const contexts = [];
const result = { schemaVersion: 1, kind: 'real-browser-rtc-smoke', startedUtc: new Date().toISOString(), base, physicalDevices: false, mouthToEarMs: null, audibleGapMs: null };
try {
  async function participant() {
    const context = await browser.newContext({ permissions: ['microphone'] }); contexts.push(context);
    const page = await context.newPage(); await page.goto(base);
    await page.addScriptTag({ content: bundle.outputFiles[0].text });
    await page.evaluate(async () => {
      const s = await (await fetch('/api/session', { method: 'POST' })).json(); window.session = s;
      window.api = async (path, body) => {
        const r = await fetch('/api/' + path, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + s.bearer }, body: JSON.stringify(body) });
        return { status: r.status, body: await r.json() };
      };
      window.room = new LK.Room(); window.received = [];
      room.on(LK.RoomEvent.TrackSubscribed, (track) => {
        if (track.kind === LK.Track.Kind.Audio) { track.attach(); received.push(track); }
      });
      await room.connect(s.url, s.token); await room.startAudio();
    });
    return page;
  }
  const [a, b] = await Promise.all([participant(), participant()]);
  result.unauthorizedPublishDenied = await b.evaluate(async () => {
    try { await room.localParticipant.setMicrophoneEnabled(true); return false; } catch (_) { return true; }
  });
  assert.ok(result.unauthorizedPublishDenied);
  const grant = await a.evaluate(() => api('floor/acquire', { requestId: 'smoke-a' })); assert.equal(grant.status, 200);
  const contender = await b.evaluate(() => api('floor/acquire', { requestId: 'smoke-b-busy' })); assert.equal(contender.status, 409);
  result.concurrentFloorDenied = true;
  await a.waitForFunction(() => room.localParticipant.permissions.canPublish);
  await a.evaluate(() => room.localParticipant.setMicrophoneEnabled(true, undefined, { dtx: false, audioPreset: { maxBitrate: 24000 } }));
  await b.waitForFunction(() => received.length > 0);
  await b.waitForFunction(async () => [...(await received[0].receiver.getStats()).values()].some((r) => r.type === 'inbound-rtp' && r.packetsReceived > 10 && r.bytesReceived > 100));
  result.receiver = await b.evaluate(async () => {
    const r = [...(await received[0].receiver.getStats()).values()].find((s) => s.type === 'inbound-rtp');
    return { packetsReceived: r.packetsReceived, bytesReceived: r.bytesReceived, jitter: r.jitter, totalAudioEnergy: r.totalAudioEnergy ?? null, concealedSamples: r.concealedSamples ?? null };
  });
  result.decodedAudioPeak = await b.evaluate(async () => {
    const ac = new AudioContext(); await ac.resume();
    const source = ac.createMediaStreamSource(new MediaStream([received[0].mediaStreamTrack]));
    const analyser = ac.createAnalyser(); source.connect(analyser);
    const buffer = new Float32Array(analyser.fftSize); let peak = 0;
    for (let i = 0; i < 15; i++) { await new Promise((r) => setTimeout(r, 50)); analyser.getFloatTimeDomainData(buffer); peak = Math.max(peak, ...buffer.map(Math.abs)); }
    await ac.close(); return peak;
  });
  assert.ok(result.decodedAudioPeak > .0001, 'Receiver must decode audio');
  await a.evaluate(() => room.localParticipant.setMicrophoneEnabled(false));
  await a.evaluate((epoch) => api('floor/release', { epoch }), grant.body.epoch);
  const next = await b.evaluate(() => api('floor/acquire', { requestId: 'smoke-b-next' }));
  assert.equal(next.status, 200); assert.ok(next.body.epoch > grant.body.epoch);
  await a.evaluate((epoch) => api('floor/release', { epoch }), grant.body.epoch);
  await b.waitForFunction(() => room.localParticipant.permissions.canPublish); result.staleReleaseFenced = true;
  await b.waitForFunction(() => !room.localParticipant.permissions.canPublish, null, { timeout: 10000 }); result.serverLeaseRevoked = true;
  await a.evaluate(() => { window.reconnected = false; room.on(LK.RoomEvent.Reconnected, () => { window.reconnected = true; }); });
  await contexts[0].setOffline(true); await a.waitForTimeout(1500); await contexts[0].setOffline(false);
  await a.waitForFunction(() => window.reconnected, null, { timeout: 30000 });
  result.signalingRecovered = true; result.passed = true;
  console.log(JSON.stringify(result, null, 2));
} finally {
  mkdirSync(import.meta.dirname + '/../../../experiments/runs', { recursive: true });
  writeFileSync(import.meta.dirname + '/../../../experiments/runs/rtc-smoke.json', JSON.stringify(result, null, 2));
  await browser.close();
}
