// SPDX-License-Identifier: Apache-2.0
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import { readFileSync, mkdirSync, writeFileSync } from 'node:fs';
const base = process.env.LAB_URL || 'http://127.0.0.1:8090';
const output = (process.env.RUN_DIR || new URL('../../../experiments/runs/', import.meta.url).pathname).replace(/\/$/, '') + '/';
const nrmEnabled = process.env.NRM_MODE !== 'baseline';
mkdirSync(output, { recursive: true });
const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream', '--autoplay-policy=no-user-gesture-required'] });
try {
  async function join() {
    const context = await browser.newContext({ permissions: ['microphone'], viewport: { width: 1400, height: 1600 }, acceptDownloads: true });
    const page = await context.newPage();
    page.on('requestfailed', (r) => { const u = new URL(r.url()); console.log('REQUEST_FAILED', u.origin + u.pathname, r.failure()?.errorText); });
    page.on('pageerror', (e) => console.log('PAGEERROR', e.message));
    await page.goto(base);
    await page.locator('flt-semantics-placeholder').waitFor({ state: 'attached' });
    await page.locator('flt-semantics-placeholder').evaluate((element) => element.click());
    if (!nrmEnabled) await page.getByRole('switch', { name: /Enable resilience policy/ }).click();
    await page.getByRole('button', { name: 'Join live room', exact: true }).click();
    await page.getByText(/Session: operator-.*healthy/).waitFor({ timeout: 20000 });
    return page;
  }
  const [a, b] = await Promise.all([join(), join()]);
  await a.bringToFront();
  const ptt = a.getByText('HOLD TO TALK · server lease, maximum 5 seconds', { exact: true });
  await ptt.scrollIntoViewIfNeeded();
  await a.waitForTimeout(250);
  const box = await ptt.boundingBox(); assert.ok(box);
  await a.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
  await a.mouse.down();
  try { await a.getByText('MICROPHONE LIVE · release to stop', { exact: true }).waitFor({ timeout: 10000 }); } catch (e) { console.log((await a.locator('flt-semantics').allTextContents())[0]); throw e; }
  await a.waitForTimeout(2000);
  await a.mouse.up();
  await a.getByText('HOLD TO TALK · server lease, maximum 5 seconds', { exact: true }).waitFor();
  await b.waitForTimeout(1000);
  async function exportTrial(page, name) {
    const downloading = page.waitForEvent('download');
    await page.getByRole('button', { name: 'Export JSON', exact: true }).click();
    const download = await downloading; await download.saveAs(output + name);
    return JSON.parse(readFileSync(output + name));
  }
  const send = await exportTrial(a, 'flutter-sender.json');
  const receive = await exportTrial(b, 'flutter-receiver.json');
  assert.ok(send.events.some((e) => e.type === 'microphone_published'));
  assert.ok(send.events.some((e) => e.type === 'floor_released'));
  if (nrmEnabled) assert.ok(send.events.some((e) => e.type === 'encoder_limit_applied'));
  assert.ok(send.samples.some((s) => s.sendBitrateBps > 0), 'Flutter sender needs measured bitrate');
  assert.ok(receive.samples.some((s) => s.receiveBitrateBps > 0), 'Flutter receiver needs measured bitrate');
  assert.ok(!send.events.some((e) => e.type === 'stats_error'), 'No stats parsing failures');
  await a.screenshot({ path: output + 'flutter-live.png', fullPage: true });
  const startup = send.events.find((e) => e.type === 'microphone_published').startupMs;
  assert.ok(Number.isFinite(startup) && startup < send.speechStartupBudgetMs);
  const queries = [...send.samples, ...receive.samples].map((s) => s.statsQueryMs).filter(Number.isFinite).sort((a,b) => a-b);
  assert.ok(queries.length > 0);
  const result = { speechStartupMs: startup, statsQueryP95Ms: queries[Math.floor((queries.length - 1) * .95)], passed: true, source: 'actual-flutter-web', clients: 2, microphone: 'Chrome synthetic capture via real WebRTC', senderSamples: send.samples.length, receiverSamples: receive.samples.length, encoderLimitApplied: send.events.some((e) => e.type === 'encoder_limit_applied'), mode: nrmEnabled ? 'nrm' : 'baseline', exportsParsed: true, physicalDeviceTest: false };
  writeFileSync(output + 'flutter-smoke.json', JSON.stringify(result, null, 2));
  console.log(JSON.stringify(result, null, 2));
} finally { await browser.close(); }
