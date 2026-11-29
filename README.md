# Call10 RTC research lab and AMRE

[![Research checks](https://github.com/nomanfindit/real-audio-PTT/actions/workflows/ci.yml/badge.svg)](https://github.com/nomanfindit/real-audio-PTT/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/nomanfindit/real-audio-PTT?include_prereleases&label=release)](https://github.com/nomanfindit/real-audio-PTT/releases)
[![Container](https://img.shields.io/badge/ghcr.io-real--audio--ptt-blue?logo=docker)](https://github.com/nomanfindit/real-audio-PTT/pkgs/container/real-audio-ptt)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)

Local real-audio PTT laboratory with an independent **Adaptive Multipath Resilience Engine (AMRE)**. The web lab supports two real LiveKit clients, server-controlled publishing permissions, real WebRTC statistics, configurable monitoring, experimental forecasting and operation deadlines. The original synthetic state-machine lab remains a separate tab.

## Quick start with Docker

No Flutter, Node.js or LiveKit installation is needed. From a clone of this repository:

```sh
docker compose up
```

Open http://127.0.0.1:8080 in two tabs, join both, and hold PTT in one. [`compose.yaml`](compose.yaml) starts a LiveKit development SFU and the prebuilt lab image `ghcr.io/nomanfindit/real-audio-ptt`, both published on loopback only with LiveKit's public example credentials. The Compose setup passed the real-browser RTC smoke tests on Docker Desktop for macOS; Linux and Windows hosts are untested.

To use a LiveKit server you already run on the host instead:

```sh
docker run --rm -p 127.0.0.1:8080:8080 \
  -e LIVEKIT_URL=ws://host.docker.internal:7880 \
  -e LIVEKIT_PUBLIC_URL=ws://127.0.0.1:7880 \
  ghcr.io/nomanfindit/real-audio-ptt:latest
```

Each [release](https://github.com/nomanfindit/real-audio-PTT/releases) also attaches the prebuilt web client with checksums. The image is a development convenience and follows the same [security policy](SECURITY.md) as the source: keep it on loopback.

## Run from source

```sh
cd apps/reference_ptt
flutter pub get
flutter build web --no-web-resources-cdn
cd ../../services/floor
npm ci
cd ../..
./scripts/start-local.sh
```

Open http://127.0.0.1:8080 in two tabs, join both, and hold PTT in one. Allow microphone access, enable playback if needed, and use headphones. The floor lease lasts at most five seconds.

## Implementation

- `packages/amre_core`: standalone deadline, forecast, capability/mode planning and eligible-route scoring.
- `packages/nrm_core`: reactive state machine, configurable elapsed-time hysteresis and generation fencing.
- `apps/reference_ptt`: real LiveKit audio, OS interface availability, RTP statistics, runtime encoder ceiling, SDK reconnect events, JSON/CSV downloads and a separate synthetic lab.
- `services/floor`: local session issuer and serialized SFU publishing authority with fenced leases and request deadlines.
- `experiments`: real-browser workload runner, acoustic probe analyzer, Linux netem helper and descriptive statistics.

The current media adapter provides one LiveKit SFU path. Multipath, packet duplication, packet-level deadline recovery, local offline P2P, priority/preemption, regional routing, native background services and remote policy distribution are not implemented. Physical handover, acoustic performance targets, energy cost and thesis hypotheses remain unvalidated. Eco/Performance/Critical are policy intents; execution is gated by actual adapter capabilities.

[Local setup and test procedures](docs/LOCAL_TESTING.md) · [Architecture V2](docs/ARCHITECTURE_V2.md) · [Original source interpretation](docs/IMPLEMENTATION.md)

Original code is licensed under [Apache-2.0](LICENSE). Dependencies retain their own licenses; see [third-party notices](THIRD_PARTY_NOTICES.md). This is a research preview, not a production or certified communications release.

## Development and research

Tested local toolchain: Flutter 3.44.0 / Dart 3.12.0, Node.js 26, Python 3.12+ (standard library tools) and LiveKit Server 1.13.11. Install these before following the quickstart. Flutter's Android integration may regenerate Gradle wrapper files during setup; native builds additionally require the Android SDK and Java 17-compatible toolchain.

Run `./scripts/check.sh` for the source checks. CI repeats these checks and builds the web client on every push. Pushing a `v*` tag runs the release workflow, which repeats the checks, publishes the container image to GitHub Packages and creates the GitHub release. Real RTC smoke tests require a running local SFU and Chrome and are documented separately.

Start with the [documentation index](docs/README.md). See [contributing](CONTRIBUTING.md), [security](SECURITY.md), [research roadmap](docs/guides/ROADMAP.md), [changelog](CHANGELOG.md), and [GitHub upload instructions](docs/guides/GITHUB_UPLOAD.md).

## Real-world applications and R&D

The recommended first pilot is on-site operations with a local SFU: routine coordination should not depend on an internet uplink when the LAN remains reachable. Moving Wi-Fi/cellular teams and hybrid site/remote operations require additional transport and authorization work. These are proposed pilots, not deployed customer claims.

Read the [use cases](docs/research/USE_CASES.md), [expanded R&D scope](docs/research/RND_SCOPE.md), and [example experiment configuration](docs/research/experiment.example.json) for workflows, gaps, measurement methods and staged deliverables.
