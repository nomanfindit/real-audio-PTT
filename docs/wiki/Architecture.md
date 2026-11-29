# Architecture

Call10 is the application and PTT session experience. AMRE is an independent policy library with no Flutter, SFU or networking dependencies. The media transport is an adapter that executes only what it supports.

## Layers

| Layer | Responsibility | Current implementation |
| --- | --- | --- |
| Call10 app | Operator interaction and configuration | Flutter web client, Android scaffold |
| PTT engine | Floor, session lifecycle, capture and playback gating | Single-room server floor, real LiveKit audio |
| AMRE | Forecast risk, enforce operation budgets, plan actions by capability | Pure-Dart trend forecast, deadlines, mode intent, route selection |
| Media adapter | Execute supported plans and report real outcomes | LiveKit SFU adapter; the SDK owns ICE and reconnect |
| Cross-cutting | Identity, telemetry, reproducibility, lifecycle | Local development sessions, JSON/CSV export, foreground lifecycle mute |

## Runtime flow

```mermaid
flowchart TD
  UI[Flutter PTT] --> Floor[Local floor authority]
  Floor --> SFU[LiveKit permissions]
  UI --> Adapter[LiveKit adapter]
  Adapter --> SFU
  Adapter --> Stats[RTC statistics and interface hints]
  Stats --> AMRE[AMRE forecast and deadline policy]
  AMRE --> Gate[Capability and transmit gates]
  Gate --> Adapter
  Stats --> Export[Trial events and JSON CSV exports]
```

## A talk burst, step by step

```mermaid
sequenceDiagram
  participant C as Client
  participant F as Floor service
  participant S as LiveKit SFU
  C->>F: POST /api/floor/acquire (requestId, budgetMs)
  F->>S: allow microphone publish
  S-->>F: acknowledged
  F-->>C: grant (epoch, remainingMs)
  C->>S: publish microphone
  Note over C,S: live audio, at most 5 s
  C->>F: POST /api/floor/release (epoch)
  F->>S: revoke publish
```

- The client attaches a **usefulness budget** to the request (250 ms by default). The server rejects a request that expired in its queue, and the client rejects a grant that arrives late.
- Microphone publication is gated by a separate **startup budget** (1500 ms by default).
- Release, reconnect, lifecycle suspension and lease expiry all close the transmit gate. There is no store-and-forward replay of an old talk burst.

## Adaptation

The live adapter polls sender and receiver statistics (250 ms while audio is active, 1000 ms idle) and feeds them to the policy:

| Condition | Requested encoder ceiling |
| --- | --- |
| Healthy | 24 kbps |
| Forecast exceeds the transport budget | 16 kbps |
| Sustained observed degradation | 12 kbps |

Reductions apply immediately. Increases need a stable recommendation for two seconds to avoid oscillation. The requested ceiling and the measured RTP bitrate are reported separately, because real encoder behaviour depends on the browser and SDK.

## Recovery

After an initial signalling or ICE failure, or once the SDK gives up reconnecting, the client keeps its intent to be connected, closes the transmit gate and schedules fresh authenticated joins with capped exponential full jitter (0.5 s initial ceiling, 30 s maximum). A stable five-second connection resets the backoff. An explicit Disconnect cancels retries.

## What this architecture does not do yet

Only one LiveKit SFU path exists. Multipath, packet duplication, per-packet deadline recovery, offline local P2P, priority and preemption, regional routing and native background services are not implemented. See [Project Status and Roadmap](Project-Status-and-Roadmap.md).

Full detail: [Architecture V2](https://github.com/nomanfindit/real-audio-PTT/blob/main/docs/ARCHITECTURE_V2.md).
