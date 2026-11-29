# Getting Started

There are three ways to run the lab. All of them serve the client at http://127.0.0.1:8080.

## Option 1: Docker Compose (recommended)

Requires only Docker.

```sh
git clone https://github.com/nomanfindit/real-audio-PTT.git
cd real-audio-PTT
docker compose up
```

This starts two containers on loopback:

| Service | Image | Ports |
| --- | --- | --- |
| `livekit` | `livekit/livekit-server:v1.13.11` in development mode | 7880 (signalling), 7881 (TCP media), 7882/udp (media) |
| `lab` | `ghcr.io/nomanfindit/real-audio-ptt:latest` | 8080 (web client and control API) |

Verified with the real-browser smoke tests on Docker Desktop for macOS. Linux and Windows hosts have not been tested yet; reports are welcome.

## Option 2: Lab image with your own LiveKit server

```sh
livekit-server --dev --bind 127.0.0.1 --node-ip 127.0.0.1 --rtc.enable_loopback_candidate
```

```sh
docker run --rm -p 127.0.0.1:8080:8080 \
  -e LIVEKIT_URL=ws://host.docker.internal:7880 \
  -e LIVEKIT_PUBLIC_URL=ws://127.0.0.1:7880 \
  ghcr.io/nomanfindit/real-audio-ptt:latest
```

`LIVEKIT_URL` is how the container reaches the SFU. `LIVEKIT_PUBLIC_URL` is the address handed to browsers.

## Option 3: From source

Tested toolchain: Flutter 3.44.0 / Dart 3.12.0, Node.js 26, Python 3.12+, LiveKit Server 1.13.11.

```sh
cd apps/reference_ptt
flutter pub get
flutter build web --no-web-resources-cdn
cd ../../services/floor
npm ci
cd ../..
./scripts/start-local.sh
```

`start-local.sh` launches LiveKit in development mode, waits for it, then starts the floor service.

## Your first talk burst

1. Open http://127.0.0.1:8080 in **two tabs** (or two browser profiles).
2. Press **Join live room** in both. Each shows `Session: operator-… · healthy`.
3. Press **Enable speaker playback** if the browser blocked autoplay.
4. In one tab, **hold** the talk button. It turns to *MICROPHONE LIVE* once the server grants the floor.
5. Release to stop. The server lease is at most five seconds.

Use headphones to avoid feedback. The first microphone permission prompt can exceed the startup budget: grant it, release, and try again.

## What you are looking at

| Area | Meaning |
| --- | --- |
| Enable resilience policy | Off gives the plain LiveKit SDK baseline with the same floor and measurements |
| AMRE proactive forecasting | Adds the trend forecast and deadline checks |
| Mode intent | Eco, Performance or Critical policy preference (see [AMRE Engine](AMRE-Engine.md)) |
| Polling and windows | Stats polling cadence and the degrade/recover hysteresis |
| Floor deadline / Speech startup | Client usefulness budgets for the grant and for opening the microphone |
| Metric tiles | Real RTC statistics for the client-to-SFU leg |
| Experiment timeline | Timestamped events for this trial |
| Export JSON / CSV | Download the trial for analysis |

Settings are changed while disconnected. Each connection starts a new trial, so export before reconnecting.

## The synthetic tab

The **Synthetic policy** tab drives the reactive state machine with simulated Healthy, Congested and Outage conditions. It uses no microphone and no live audio, and is useful for seeing the controller states without a second client.

![Synthetic policy tab](https://raw.githubusercontent.com/nomanfindit/real-audio-PTT/main/docs/assets/lab-synthetic.png)

## Next

- [Testing](Testing.md) to run the automated checks.
- [Troubleshooting and FAQ](Troubleshooting-and-FAQ.md) if something does not work.
