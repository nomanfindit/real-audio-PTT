// SPDX-License-Identifier: Apache-2.0
// Repeats the actual Flutter two-client healthy-network protocol in paired order.
// Seed controls order only; real networks and WebRTC are not deterministic.
import { spawn } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
const pairs = Number(process.argv[2] || 3);
let seed = Number(process.argv[3] || 42) >>> 0;
if (!Number.isInteger(pairs) || pairs < 1 || pairs > 1000) throw new Error('pairs must be 1..1000');
const initialSeed = seed;
function random() { seed = (Math.imul(1664525, seed) + 1013904223) >>> 0; return seed / 2 ** 32; }
const root = resolve(import.meta.dirname, '../../../experiments/runs', `benchmark-${Date.now()}`);
mkdirSync(root, { recursive: true });
const manifest = { schemaVersion: 1, seed: initialSeed, pairs, scenario: 'healthy local SFU, two Chrome fake-mic clients', seedScope: 'trial order only', trials: [], limitations: 'No physical handover, NetEm impairment, acoustic latency or battery measurement. This runner validates the protocol, not thesis hypotheses.' };
for (let pair = 0; pair < pairs; pair++) {
  const modes = random() < .5 ? ['baseline', 'nrm'] : ['nrm', 'baseline'];
  for (const mode of modes) {
    const dir = resolve(root, `pair-${pair}-${mode}`); mkdirSync(dir);
    const trial = { pairId: pair, mode, startedUtc: new Date().toISOString(), directory: dir };
    const child = spawn(process.execPath, [resolve(import.meta.dirname, 'flutter-smoke.mjs')], { env: { ...process.env, NRM_MODE: mode, RUN_DIR: dir }, stdio: ['ignore', 'pipe', 'pipe'] });
    let output = '';
    child.stdout.on('data', (x) => { output += x; }); child.stderr.on('data', (x) => { output += x; });
    const timeout = setTimeout(() => child.kill('SIGTERM'), 120000);
    const code = await new Promise((r) => child.on('exit', r)); clearTimeout(timeout);
    writeFileSync(resolve(dir, 'run.log'), output);
    trial.passed = code === 0; trial.exitCode = code;
    if (code === 0) trial.result = JSON.parse(readFileSync(resolve(dir, 'flutter-smoke.json')));
    manifest.trials.push(trial);
    writeFileSync(resolve(root, 'manifest.json'), JSON.stringify(manifest, null, 2));
    console.log(`pair ${pair + 1}/${pairs} ${mode}: ${trial.passed ? 'pass' : 'FAIL'}`);
  }
}
console.log(`Saved ${root}/manifest.json; failures retained: ${manifest.trials.filter((t) => !t.passed).length}`);
if (manifest.trials.some((t) => !t.passed)) process.exitCode = 1;
