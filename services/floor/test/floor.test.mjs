// SPDX-License-Identifier: Apache-2.0
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Floor } from '../floor.mjs';
function setup(permission = async () => {}) {
  let time = 0, epoch = 0;
  const f = new Floor({ permission, now: () => time, nextEpoch: () => ++epoch });
  return { f, advance: (t) => { time = t; } };
}
test('100 competing requests grant one holder', async () => {
  const { f } = setup();
  const results = await Promise.allSettled(Array.from({ length: 100 }, (_, i) => f.acquire(`p${i}`, `r${i}`)));
  assert.equal(results.filter((r) => r.status === 'fulfilled').length, 1);
});
test('retries are idempotent; stale release cannot revoke new epoch', async () => {
  const { f, advance } = setup();
  const a = await f.acquire('a', 'a');
  assert.equal((await f.acquire('a', 'a')).epoch, a.epoch);
  advance(5001);
  const b = await f.acquire('b', 'b');
  await f.release('a', a.epoch);
  assert.equal(f.publicGrant().epoch, b.epoch);
  assert.ok(b.epoch > a.epoch);
});
test('failed revoke blocks a new speaker', async () => {
  const { f, advance } = setup(async (_, enabled) => { if (!enabled) throw new Error('unreachable'); });
  await f.acquire('a', 'a'); advance(5001);
  await assert.rejects(f.acquire('b', 'b'), /unreachable/);
  assert.equal(f.publicGrant().identity, 'a');
});
test('uncertain grant RPC is revoked before another grant', async () => {
  const calls = [];
  const { f } = setup(async (identity, enabled) => {
    calls.push([identity, enabled]);
    if (identity === 'a' && enabled) throw new Error('uncertain');
  });
  await assert.rejects(f.acquire('a', 'a'));
  await f.acquire('b', 'b');
  assert.deepEqual(calls, [['a', true], ['a', false], ['b', true]]);
});
test('a late permission grant is revoked and never returned ready', async () => {
  let time = 0; const calls = [];
  const f = new Floor({ now: () => time, nextEpoch: () => 1, permission: async (id, enabled) => { calls.push([id, enabled]); if (enabled) time = 300; } });
  await assert.rejects(f.acquire('a', 'a', 250), /deadline/);
  assert.equal(f.publicGrant(), null);
  assert.deepEqual(calls, [['a', true], ['a', false]]);
});
test('queued requests expire before invoking the SFU', async () => {
  let time = 0, unlock; const calls = [];
  const f = new Floor({ now: () => time, nextEpoch: () => 1, permission: async (id, enabled) => { calls.push([id, enabled]); if (enabled) await new Promise((r) => { unlock = r; }); } });
  const a = f.acquire('a', 'a', 1000);
  await new Promise((r) => setImmediate(r));
  const b = f.acquire('b', 'b', 100);
  time = 200; unlock(); await a;
  await assert.rejects(b, /deadline expired/);
  assert.deepEqual(calls, [['a', true]]);
});
