<div align="center">

# Call10 · Real-Audio PTT Lab

**An open push-to-talk research lab with real WebRTC audio, a fenced floor-control server,<br>and AMRE, a standalone engine that plans around network trouble before it is heard.**

[![Research checks](https://github.com/nomanfindit/real-audio-PTT/actions/workflows/ci.yml/badge.svg)](https://github.com/nomanfindit/real-audio-PTT/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/nomanfindit/real-audio-PTT?include_prereleases&label=release)](https://github.com/nomanfindit/real-audio-PTT/releases)
[![Container](https://img.shields.io/badge/ghcr.io-real--audio--ptt-blue?logo=docker)](https://github.com/nomanfindit/real-audio-PTT/pkgs/container/real-audio-ptt)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)
[![Stars](https://img.shields.io/github/stars/nomanfindit/real-audio-PTT?style=flat&logo=github)](https://github.com/nomanfindit/real-audio-PTT/stargazers)

[Quick start](#-quick-start) · [What's inside](#-whats-inside) · [How it works](#-how-it-works) · [Wiki](https://github.com/nomanfindit/real-audio-PTT/wiki) · [Roadmap](docs/guides/ROADMAP.md) · [Contribute](#-contributing)

<img src="docs/assets/lab-talking.png" alt="The lab during a live talk burst: floor granted, microphone live, real RTC statistics and the experiment timeline" width="820">

<sub>A real talk burst between two browser clients through a local LiveKit SFU. Every number on screen is measured, and anything unmeasured says so.</sub>

</div>

## ✨ Why this exists

Push-to-talk lives or dies in the first few hundred milliseconds: who gets the floor, how fast the microphone opens, and what happens when the network degrades mid-sentence. Most demos fake the hard parts. This lab does not.

- 🎙️ **Real audio, not a simulation.** Two clients talk through a real LiveKit SFU with real WebRTC statistics.
- 🔒 **One speaker at a time, enforced by the server.** The floor service grants fenced, five-second publishing leases and revokes them at the SFU.
- 🧠 **AMRE plans ahead.** A pure-Dart library forecasts RTT and loss trends, enforces deadlines, and only requests actions the transport can actually perform.
- 📊 **Built for experiments.** Versioned JSON/CSV exports, a seeded paired-trial runner, acoustic probe analysis and descriptive statistics.
- 🧪 **Honest by design.** Unsupported capabilities are reported as unsupported, and unmeasured values stay empty instead of being invented.

## 🚀 Quick start

No Flutter, Node.js or LiveKit installation is needed. You need Docker and a clone of this repository:

```sh
git clone https://github.com/nomanfindit/real-audio-PTT.git
cd real-audio-PTT
docker compose up
```

Open http://127.0.0.1:8080 in **two tabs**, press **Join live room** in both, then hold the talk button in one. Allow microphone access and use headphones to avoid feedback.

[`compose.yaml`](compose.yaml) starts a LiveKit development SFU and the prebuilt lab image, both on loopback only. This setup passed the real-browser RTC smoke tests on Docker Desktop for macOS; Linux and Windows hosts are untested.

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

## 📦 What's inside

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

## 🧭 How it works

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

## 📍 Project status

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

## 📚 Documentation

| Start here | Go deeper |
| --- | --- |
| [Wiki](https://github.com/nomanfindit/real-audio-PTT/wiki) | [Architecture V2](docs/ARCHITECTURE_V2.md) |
| [Local testing](docs/LOCAL_TESTING.md) | [Research protocol](docs/guides/RESEARCH.md) |
| [API and configuration](docs/guides/API.md) | [R&D scope](docs/research/RND_SCOPE.md) |
| [Real-world use cases](docs/research/USE_CASES.md) | [Validation record](docs/VALIDATION.md) |

The full index is in [docs/README.md](docs/README.md).

## 🤝 Contributing

Contributions, experiment reports and critical reviews are welcome. Good first areas:

- Run the lab on **Linux or Windows** and report whether the Compose setup works.
- Try it on **two physical devices** over a LAN and share what broke.
- Add a second **media adapter** or a new forecasting baseline to AMRE.

Run `./scripts/check.sh` before opening a pull request, and read [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md). Pushing a `v*` tag runs the release workflow, which repeats the checks, publishes the container image and creates the GitHub release.

If this project is useful to your work, a ⭐ helps other people find it.

## 📄 License

Original code is licensed under [Apache-2.0](LICENSE). Dependencies keep their own licenses; see the [third-party notices](THIRD_PARTY_NOTICES.md).
