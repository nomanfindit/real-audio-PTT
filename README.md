<div align="center">

# Call10 · Real-Audio PTT Lab

**A push-to-talk research lab you can run with one command: real WebRTC audio through a LiveKit SFU,<br>a floor-control server with fenced leases, and a small Dart engine that reacts to a degrading network before the audio does.**

[![Research checks](https://github.com/nomanfindit/real-audio-PTT/actions/workflows/ci.yml/badge.svg)](https://github.com/nomanfindit/real-audio-PTT/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/nomanfindit/real-audio-PTT?include_prereleases&label=release)](https://github.com/nomanfindit/real-audio-PTT/releases)
[![Container](https://img.shields.io/badge/ghcr.io-real--audio--ptt-blue?logo=docker)](https://github.com/nomanfindit/real-audio-PTT/pkgs/container/real-audio-ptt)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)

[Quick start](#quick-start) · [Design notes](#design-notes) · [What's inside](#whats-inside) · [Status](#project-status) · [Wiki](https://github.com/nomanfindit/real-audio-PTT/wiki) · [Roadmap](docs/guides/ROADMAP.md) · [Contribute](#contributing)

<img src="docs/assets/lab-talking.png" alt="The lab during a live talk burst: floor granted, microphone live, real RTC statistics and the experiment timeline" width="820">

<sub>A real talk burst between two browser clients through a local LiveKit SFU. Every number on screen is measured, and anything unmeasured says so.</sub>

</div>

## Why this exists

Push-to-talk is decided in the first few hundred milliseconds: who gets the floor, how fast the microphone opens, and what happens when the network degrades mid-sentence. This lab is a place to test ideas about that against real media instead of a simulator, and to say precisely what was measured and what was not.

- **Real audio.** Two clients talk through a real LiveKit SFU, and the numbers on screen are real WebRTC statistics.
- **One speaker at a time, enforced by the server.** The floor service grants fenced, five-second publishing leases and revokes them at the SFU, so a misbehaving client cannot keep talking.
- **A policy engine with no I/O.** AMRE is a pure-Dart library that forecasts RTT and loss trends, enforces deadlines, and only requests actions the transport says it can perform.
- **Built for experiments.** Versioned JSON/CSV exports, a seeded paired-trial runner, an acoustic probe analyzer and summary statistics.
- **No invented numbers.** Unsupported capabilities are reported as unsupported, and unmeasured values stay empty.

It is a research preview. The [status table](#project-status) lists what does not exist yet, and it is a long list.

## Quick start

No Flutter, Node.js or LiveKit installation is needed, only Docker:

```sh
git clone https://github.com/nomanfindit/real-audio-PTT.git
cd real-audio-PTT
docker compose up
```

Open http://127.0.0.1:8080 in **two tabs**, press **Join live room** in both, then hold the talk button in one. Allow microphone access and use headphones to avoid feedback.

[`compose.yaml`](compose.yaml) starts a LiveKit development SFU and the prebuilt lab image, both bound to loopback only, using LiveKit's public example credentials. CI runs this exact path on Linux on every push and sends real WebRTC audio through it with two headless Chrome clients; it was also verified on Docker Desktop for macOS. Windows is untested.

Without cloning:

```sh
curl -fsSL https://raw.githubusercontent.com/nomanfindit/real-audio-PTT/main/compose.yaml | docker compose -f - up
```

<details>
<summary><b>Use a LiveKit server you already run</b></summary>

```sh
docker run --rm -p 127.0.0.1:8080:8080 \
  -e LIVEKIT_URL=ws://host.docker.internal:7880 \
  -e LIVEKIT_PUBLIC_URL=ws://127.0.0.1:7880 \
  ghcr.io/nomanfindit/real-audio-ptt:latest
```

</details>

<details>
<summary><b>Run from source</b></summary>

Tested toolchain: Flutter 3.44.0 / Dart 3.12.0, Node.js 26, Python 3.12+ and LiveKit Server 1.13.11.

```sh
cd apps/reference_ptt
flutter pub get
flutter build web --no-web-resources-cdn
cd ../../services/floor
npm ci
cd ../..
./scripts/start-local.sh
```

Then open http://127.0.0.1:8080 in two tabs. See [local testing](docs/LOCAL_TESTING.md) for two-device setup, smoke tests and troubleshooting.

</details>

## Design notes

The decisions that shape the system, and the places most worth criticising:

- **The lease clock starts before the SFU call.** A grant's five-second deadline is set before the permission RPC, so a slow SFU cannot stretch a speaker's turn.
- **Revocation fails closed.** If removing the previous speaker's publish permission fails, the floor stays held and nobody else is granted it until revocation succeeds. A stuck floor is annoying; two people publishing is the bug this exists to prevent.
- **Epochs are fenced and persisted.** Every grant gets a monotonically increasing epoch written to disk. A release carrying an old epoch is a no-op, so a delayed release cannot end someone else's turn.
- **Requests carry a usefulness deadline.** The client says how long a grant is still worth having (250 ms by default). The server rejects requests that expired in its queue, and the client discards a grant that arrives late instead of opening the microphone after you have stopped caring.
- **The forecast is deliberately simple.** It is a least-squares trend over the last four seconds of RTT and loss, projected at most 750 ms ahead, and it needs at least four fresh samples before it says anything. The confidence score is a fit heuristic, not a probability, and the code says so.
- **Capabilities gate intent.** "Critical" mode would like packet duplication, but the only adapter is a single SFU path, so the plan reports duplication as unavailable instead of pretending. Modes do not conjure network paths.
- **Downgrades are immediate, upgrades wait.** The encoder ceiling drops as soon as the policy asks (24 → 16 → 12 kbps) and only rises after two seconds of stable recommendation, to avoid oscillation.

The floor authority is about [60 lines](services/floor/floor.mjs) and the policy engine about [270](packages/amre_core/lib/amre_core.dart), so both are quick to read and criticise.

## What's inside

| Component | What it does | Stack |
| --- | --- | --- |
| [`packages/amre_core`](packages/amre_core) | Adaptive Multipath Resilience Engine: trend forecast, deadlines, capability and mode planning, eligible-route scoring. No Flutter or network dependencies. | Dart |
| [`packages/nrm_core`](packages/nrm_core) | Reactive resilience state machine with elapsed-time hysteresis and generation fencing. | Dart |
| [`apps/reference_ptt`](apps/reference_ptt) | The lab client: live LiveKit audio, RTC statistics, runtime encoder ceiling, reconnect handling, JSON/CSV export and a separate synthetic lab. | Flutter |
| [`services/floor`](services/floor) | Session issuer and serialized floor authority with fenced leases and request deadlines. | Node.js |
| [`experiments`](experiments) | Real-browser workload runner, acoustic probe analyzer, Linux NetEm helper and statistics. | Python, JS |

Use AMRE on its own in any Dart project:

```dart
import 'package:amre_core/amre_core.dart';

final policy = AmrePolicy(mode: OperatingMode.performance);
policy.add(NetworkPoint(
  at: const Duration(milliseconds: 250), rttMs: 80, lossPercent: 0,
));
final plan = policy.evaluate(
  now: const Duration(milliseconds: 250),
  deadline: const Deadline(
    createdAt: Duration.zero, budget: Duration(milliseconds: 1000),
  ),
);
// One observation is not enough: the plan observes instead of inventing a forecast.
```

## How it works

```mermaid
flowchart LR
  UI[Flutter PTT client] -->|request floor| Floor[Floor authority]
  Floor -->|grant or revoke publish| SFU[LiveKit SFU]
  UI --> Adapter[LiveKit adapter]
  Adapter <-->|real audio| SFU
  Adapter --> Stats[RTC statistics]
  Stats --> AMRE[AMRE forecast and deadlines]
  AMRE --> Gate[Capability and transmit gates]
  Gate --> Adapter
  Stats --> Export[JSON and CSV exports]
```

1. **Hold to talk.** The client asks the floor service for the floor with a usefulness budget (250 ms by default). A late grant is rejected instead of opening the microphone too late.
2. **The server decides.** The floor service grants one fenced lease at a time and flips publishing permission at the SFU. Stale releases and expired requests are harmless.
3. **AMRE watches the transport.** It fits a trend to recent RTT and loss observations and, when the forecast exceeds the budget, lowers the encoder ceiling before audio visibly degrades.
4. **Everything is recorded.** Each trial exports its settings, event timeline and real RTC samples for paired comparison of SDK baseline, reactive and proactive policies.

<div align="center">
<img src="docs/assets/lab-synthetic.png" alt="The synthetic policy tab with network controls for healthy, congested and outage conditions" width="720">

<sub>The synthetic tab drives the reactive state machine with simulated network conditions. No microphone needed.</sub>
</div>

## Project status

This is a **research preview**. It is not a production or certified communications release, and the table below is deliberately blunt.

| Works today | Not implemented yet |
| --- | --- |
| Real two-client audio through one LiveKit SFU | Multipath and packet duplication |
| Server-enforced exclusive floor with fenced leases | Priority and preemption |
| Trend forecast, operation deadlines, encoder ceiling control | Per-packet deadline recovery |
| Automatic rejoin with capped, jittered backoff | Offline local P2P and regional routing |
| JSON/CSV exports and seeded paired browser workloads | Native background services |
| Unit tests for both cores, the floor service and the app; real-browser smoke tests | Physical handover, acoustic latency and energy measurements |

Eco, Performance and Critical are policy intents; execution is gated by what the adapter can actually do. The performance targets in the [roadmap](docs/guides/ROADMAP.md) are research hypotheses, not results.

## Documentation

| Start here | Go deeper |
| --- | --- |
| [Wiki](https://github.com/nomanfindit/real-audio-PTT/wiki) | [Architecture V2](docs/ARCHITECTURE_V2.md) |
| [Local testing](docs/LOCAL_TESTING.md) | [Research protocol](docs/guides/RESEARCH.md) |
| [API and configuration](docs/guides/API.md) | [R&D scope](docs/research/RND_SCOPE.md) |
| [Real-world use cases](docs/research/USE_CASES.md) | [Validation record](docs/VALIDATION.md) |

The full index is in [docs/README.md](docs/README.md).

## Contributing

Contributions, experiment reports and critical reviews are welcome. Good first areas:

- Run the Compose setup on **Windows** and report whether it works.
- Try it on **two physical devices** over a LAN and share what broke.
- Add a second **media adapter** or a new forecasting baseline to AMRE.

Run `./scripts/check.sh` before opening a pull request, and read [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md). Pushing a `v*` tag runs the release workflow, which repeats the checks, publishes the container image and creates the GitHub release.

## License

Original code is licensed under [Apache-2.0](LICENSE). Dependencies keep their own licenses; see the [third-party notices](THIRD_PARTY_NOTICES.md).
