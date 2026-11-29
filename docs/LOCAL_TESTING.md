# Local RTC and research testing

## Start the real lab

Install Flutter/Dart, Node.js and LiveKit Server. Dependencies are locked in `pubspec.lock` and `services/floor/package-lock.json`. The local environment has LiveKit Server 1.13.11, Flutter LiveKit SDK 2.14.0 and flutter_webrtc 1.6.3.

From the repository root:

```sh
cd apps/reference_ptt
flutter pub get
flutter build web --no-web-resources-cdn
cd ../../services/floor
npm ci
cd ../..
./scripts/start-local.sh
```

Open http://127.0.0.1:8080 in two browser tabs or isolated browser profiles. Join both, enable speaker playback if autoplay is blocked, then hold PTT in one client for less than five seconds. Use headphones to avoid feedback. The first microphone permission prompt may exceed the startup budget: grant permission, release, and try again. No speech is buffered while waiting for permission or floor authorization.

Exports contain versioned manifests, selected settings, trial IDs, monotonic timestamps, UTC labels, SDK versions, event timelines and real RTC samples. JSON contains events and measurements; CSV contains measurements. Missing measurements stay empty/null. The rolling client buffer retains 10,000 events and samples. Export before starting a new connection; each connection resets the trial.

### Two-device setup

The default services bind loopback and accept local development sessions without user enrollment. Two browser clients on one machine are verified. A second physical device requires the same reachable SFU plus a control endpoint and a valid secure web origin. On Android, build with `--dart-define=LAB_URL=http://<lab-host>:8080` for a controlled LAN debug test and set `LIVEKIT_PUBLIC_URL=ws://<lab-host>:7880` on the floor service. Start LiveKit bound to the appropriate LAN interface and open its configured media ports. The debug Android manifest permits cleartext for this lab only; browser microphone access on a remote LAN URL normally requires HTTPS. Never place the local development service on a public interface as a production system.

Wi-Fi-to-cellular trials require an SFU/control endpoint reachable from both networks, typically TLS-hosted test infrastructure or a routed private VPN. Loopback-only testing cannot demonstrate physical handover. No Android/iOS device test has yet been completed. Native background audio and iOS packaging are not implemented.

## Automated verification

```sh
(cd packages/nrm_core && dart test)
(cd packages/amre_core && dart test)
(cd services/floor && npm test)
(cd apps/reference_ptt && flutter analyze && flutter test && flutter build web --no-web-resources-cdn)
python3 -m unittest discover -s experiments/audio -v
LAB_URL=http://127.0.0.1:8080 node services/floor/test/rtc-smoke.mjs
LAB_URL=http://127.0.0.1:8080 node services/floor/test/flutter-smoke.mjs
```

Browser tests use Playwright with installed Chrome and synthetic microphone input. Media traverses real WebRTC/SFU connections. The SDK smoke test verifies decoded nonzero audio, unauthorized publishing denial, exclusive floor, stale-release fencing, server lease revocation and signaling reconnect. Browser offline emulation tests signaling recovery, not actual radio switching or UDP impairment. The Flutter test verifies real publishing, positive send/receive RTP bitrate, successful encoder-limit calls and exported JSON. These tests do not measure speaker-to-ear latency.

Run paired healthy-network browser protocols repeatedly:

```sh
LAB_URL=http://127.0.0.1:8080 node services/floor/test/benchmark.mjs 100 42
```

The first argument is pair count; the second is an order-randomization seed. Results and failures are retained per pair/mode in `experiments/runs`. The seed controls trial order, not nondeterministic browser scheduling or real network conditions. Baseline and AMRE runs share the same floor service and workload. The runner is not a complete thesis evaluation or power analysis.

## Actual acoustic latency and tone interruptions

Generate a 3-second probe with `python3 experiments/audio/probe.py generate /tmp/call10-probe.wav`. Play it into the transmitting device while its PTT grant is active. A **single shared-clock stereo recorder** captures the source/reference acoustically on the left and the receiving speaker on the right. Isolate the receiver microphone channel from the source speaker so direct leakage cannot masquerade as low latency. Calibrate recorder gain, noise threshold, acoustic propagation and channel skew.

Analyze the stereo signed 16-bit PCM recording:

```sh
python3 experiments/audio/probe.py analyze capture.wav --threshold 0.02
```

The tool reports onset delay and missing-tone intervals at 10 ms resolution. It fails when either channel contains no detected tone; retain that failed trial. It is an acoustic tone method, not full speech intelligibility or per-frame mouth-to-ear measurement. Unit tests use a synthetic 140 ms delay/40 ms interruption fixture solely to verify the analyzer, not as Call10 performance results.

## Real network impairment

`experiments/netem/impair.sh` configures seeded Linux netem in a dedicated network namespace. It refuses the PID-1 namespace and does not run on macOS. Apply it independently in both endpoint namespaces for bidirectional shaping. Example inside a Linux experiment host:

```sh
sudo ip netns exec sender ./experiments/netem/impair.sh veth0 apply 150 30 5 128 42
sudo ip netns exec receiver ./experiments/netem/impair.sh veth0 apply 150 30 5 128 42
# Always clean up after the experiment.
sudo ip netns exec sender ./experiments/netem/impair.sh veth0 clear
sudo ip netns exec receiver ./experiments/netem/impair.sh veth0 clear
```

The script assumes the namespaces, routing and named interfaces are already created. Half the requested RTT is applied per direction; jitter is specified per direction. Namespace/container kernels must support netem's seed/rate options. This script was syntax-checked on macOS; no Linux impairment run has been executed here. Burst-loss profiles, automated topology provisioning and interface switching remain work.

## Analysis and limitations

`python3 experiments/analysis/summarize.py trial.json` reports descriptive P50/P95/P99 from real exports. Within-trial samples are correlated; they are not independent trials. Confidence intervals, failure-rate intervals, paired effect-size analysis, bandwidth/energy tradeoffs and sufficiently powered benchmark campaigns are still required. CPU, memory, battery, mouth-to-ear latency, audible speech gaps and handover success are not fabricated from RTC counters.

The floor authority is a single-process Node development service, selected because Node and the LiveKit server SDK are available locally; the proposal's Go/PostgreSQL backend remains an integration target. LiveKit API secrets stay server-side. Session bearers are scoped to one generated participant. Monotonic leases and disk-persisted epochs fence stale releases; server restarts remove participants from the dedicated lab room. SFU RPC failure blocks the next grant until revocation succeeds.

This is not a production authorization model: session enrollment is open locally, state is process-local, there is no multi-process leader election, no priority/preemption policy, and no per-packet server epoch verification. LiveKit refreshed-token/rejoin behavior must be hardened before untrusted-client or production floor guarantees are claimed. In-flight media and event-loop/RPC delays also mean lease expiry is not an instantaneous packet cutoff.

`python3 experiments/analysis/benchmark_summary.py experiments/runs/<benchmark>/manifest.json` computes all-trial failure rates with Wilson 95% intervals and a seeded bootstrap interval for the per-pair mean receive-bitrate difference. The bitrate contrast is explicitly conditional on complete successful pairs; missing/failed pairs are counted separately. One pair yields no effect interval. Independence and sufficient sample size are prerequisites; these statistics do not turn the smoke workload into a validated experiment.

For the Android emulator, `10.0.2.2` reaches host-loopback **HTTP**, but the SFU URL and advertised ICE candidates must also be reachable from the emulator. The API's default `ws://127.0.0.1:7880` response is intended for desktop browser clients, not emulator loopback. Use a controlled LAN-reachable LiveKit address and matching `LIVEKIT_PUBLIC_URL` for native tests; do not assume changing the API URL alone makes media reachable.

### Recovery without Internet reachability assumptions

The live client now retains connection intent after initial signaling/ICE failure and SDK reconnect exhaustion, closes the transmit gate, and schedules fresh authenticated joins with capped exponential full jitter (0.5 s initial ceiling, 30 s maximum). Interface changes can wake a waiting attempt; they do not determine whether a media route is reachable. Explicit Disconnect/disposal cancels retries; administrative removal and room deletion do not auto-enroll again. Retry events remain in the trial timeline. A stable five-second connection resets backoff.

The same-machine launcher pins both bind and advertised node IP to `127.0.0.1`, avoiding reliance on a Wi-Fi address for localhost media. This configuration is intentionally not a LAN/phone configuration. The local web renderer is bundled; no public reachability check is required to join a local SFU. LAN-only operation still requires reachable signaling and media addresses; complete loss of all links pauses live speech. Direct offline P2P and alternate-transport failover are still pending.

`LAB_URL=http://127.0.0.1:8080 node services/floor/test/recovery-smoke.mjs` blocks nonlocal HTTP requests, initially blocks the session endpoint, checks automatic retry/rejoin once restored, then checks manual-stop cancellation. It does not switch physical radios or emulate all ICE failures.
