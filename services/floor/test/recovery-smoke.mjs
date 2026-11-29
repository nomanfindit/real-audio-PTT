// SPDX-License-Identifier: Apache-2.0
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
const base = process.env.LAB_URL || 'http://127.0.0.1:8080';
const browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });
try {
  const context = await browser.newContext({ permissions: ['microphone'], viewport: { width: 1400, height: 1600 } });
  let blocked = true, attempts = 0;
  await context.route('**/*', async route => {
    const url = new URL(route.request().url());
    if (!['127.0.0.1', 'localhost'].includes(url.hostname)) return route.abort(); // No Internet services.
    if (url.pathname === '/api/session') {
      attempts++;
      if (blocked) return route.abort();
    }
    return route.continue();
  });
  const page = await context.newPage(); await page.goto(base);
  await page.locator('flt-semantics-placeholder').waitFor({ state: 'attached' });
  await page.locator('flt-semantics-placeholder').evaluate(e => e.click());
  await page.getByRole('button', { name: 'Join live room', exact: true }).click();
  await page.getByText('Waiting for a reachable media path · retrying automatically', { exact: true }).waitFor();
  await page.waitForTimeout(1500); assert.ok(attempts >= 2);
  blocked = false;
  try { await page.getByText(/Session: operator-.*healthy/).waitFor({ timeout: 20000 }); } catch (e) { console.log((await page.locator('flt-semantics').allTextContents())[0]); throw e; }
  await page.getByRole('button', { name: 'Disconnect', exact: true }).click();
  blocked = true;
  await page.getByRole('button', { name: 'Join live room', exact: true }).click();
  await page.getByText('Waiting for a reachable media path · retrying automatically', { exact: true }).waitFor();
  await page.getByRole('button', { name: 'Disconnect', exact: true }).click();
  const stoppedAt = attempts; await page.waitForTimeout(2500);
  assert.equal(attempts, stoppedAt, 'Explicit disconnect must cancel retries');
  console.log(JSON.stringify({ passed: true, failedAttemptsRetried: true, automaticRejoin: true, stopCancelsRetries: true, internetHttpBlocked: true }));
} finally { await browser.close(); }
