# Call10 Architecture V2 and AMRE

Call10 owns the application and PTT session experience. **Adaptive Multipath Resilience Engine (AMRE)** is an independent pure-Dart library under `packages/amre_core`, with no Flutter, Call10, SFU or networking dependencies. The existing `nrm_core` remains the reactive state controller. Original code is licensed under Apache-2.0; dependency licenses remain separate.

The proposed thesis is *Adaptive Multipath and Deadline-Aware Network Resilience for Ultra-Low-Latency Push-to-Talk Communication*. The hypothesis and proposed performance benchmarks are research targets; this repository has not established those outcomes.

## Architectural boundaries

| Layer | Responsibility | Local implementation |
| --- | --- | --- |
| Call10 app | Operator interaction and configuration | Flutter web/Android scaffold |
| PTT engine | Floor, session lifecycle, capture and playback gating | Single-room server floor, real LiveKit audio |
| AMRE | Forecast risk, enforce operation budgets, plan actions by capabilities | Pure-Dart trend forecast, deadlines, mode intent and route selection |
| Media adapters | Execute supported plans and report actual outcomes | LiveKit SFU adapter; SDK owns ICE/reconnect |
| Cross-cutting | Identity, telemetry, reproducibility, native lifecycle | Local dev sessions, JSON/CSV, foreground lifecycle mute; production identity/background/remote policy pending |

## Predict before failure and bound work by usefulness

AMRE fits a trend to recent real transport observations and projects RTT and loss over a bounded 750 ms horizon. At least four fresh observations spanning 500 ms are required; the fit/support heuristic must exceed 0.5 and risk must persist for 250 ms. The heuristic is not a calibrated failure probability. RTT is a transport signal, not a mouth-to-ear estimate. There is no trained predictive model or validated improvement claim.

When a forecast exceeds the experimental transport budget, the live adapter can lower its encoder ceiling to 16 kbps before the reactive controller reaches its degradation state. Sustained observed degradation requests 12 kbps. Healthy policy requests 24 kbps. Runtime `RTCRtpSender.setParameters` results and measured RTP bitrate are reported separately. Actual encoder behavior remains browser/SDK dependent.

The planner can request warm standby or selective duplication only when the adapter explicitly declares support. The current LiveKit adapter declares neither. Unsupported intents are exported, not presented as executed actions. Mode selection does not conjure additional network paths.

A floor request has a configurable absolute client usefulness budget (initially 250 ms), separate from the server's 5-second exclusive lease. The server rejects expired queued requests and revokes permissions if its grant RPC exceeds the submitted budget. The client rejects a late grant and gates microphone publication by a separate startup budget (initially 1500 ms). Release, reconnect, lifecycle suspension and lease expiry close the transmit gate. There is no store-and-forward replay of a previous talk burst. These operation deadlines do **not** implement per-RTP-packet deadline dropping or prevent SDK-internal retransmission.

The standalone `Deadline.canArrive` primitive supports future frame admission using measured transit estimates. `selectRoute` excludes unauthorized, unready, stale-generation and deadline-infeasible routes, then scores normalized latency, gap, energy and bandwidth costs with a switching penalty. These are tested planning primitives; real multi-route cost measurements, dwell-based commit coordination and playout deduplication are not integrated.

## Modes and capability limits

| Mode intent | Policy preference | Current available execution |
| --- | --- | --- |
| Eco | Avoid additional paths, weight energy/data more heavily | Single SFU path and audio protection |
| Performance | Prepare warm fallback when supported | Audio protection; standby reported unsupported |
| Critical | Request selective critical-packet duplication when supported | Audio protection; duplication and standby reported unsupported |

Mode names describe policy intent. They do not imply measured battery consumption, platform concurrency support or mission-critical certification. The active/idle polling controls remain explicit per-experiment settings rather than implied service guarantees.

## V2 work that requires new adapters or infrastructure

- Direct WebRTC with authenticated local discovery/signaling for LAN-only operation without an Internet SFU. No internet does not imply no local network; radios and OS policies still constrain reachability.
- Native Android/iOS interface binding and simultaneous-path probes before multipath claims. A browser cannot force Wi-Fi/cellular routing.
- Receiver-coordinated cutover and sequence/epoch deduplication before selective packet duplication. Two independent SFU tracks do not provide transparent multipath RTP.
- Measured per-frame playout deadlines, selective recovery and packet access; current LiveKit APIs do not expose a packet scheduler.
- Priority/preemption authorization in the floor backend. Current floor is first-acquirer-wins; no emergency priority semantics exist.
- Regional SFU placement and authenticated route negotiation; current deployment is one local SFU.
- Platform background services, production enrollment/authentication, durable distributed floor state and signed remote policy configuration.

## Benchmarks to evaluate, not advertise

Local PTT feedback ≤30 ms; healthy floor grant ≤100 ms; p95 mouth-to-ear ≤200 ms; multipath handover interruption ≤100 ms; p95 single-path recovery ≤1 s; no initial clipping under declared conditions; session recovery ≥99.9% in a sufficiently large declared test set. There are no measured results for these targets yet. UI acknowledgment is distinct from authenticated transmit readiness.

### Performance iteration

The live adapter issues independent sender/receiver stats requests concurrently and accounts for query duration in its polling cadence. Track subscription and unmute events wake monitoring immediately instead of waiting for an idle interval; generation fencing prevents superseded loops from rescheduling. Encoder bitrate reductions remain immediate, while upgrades require a stable recommendation for two seconds to reduce oscillation. These changes optimize monitoring and adaptation; they do not establish an acoustic latency or CPU/energy improvement. Per-sample query time and per-burst startup time are exported for measurement.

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
