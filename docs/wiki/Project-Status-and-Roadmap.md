# Project Status and Roadmap

**Current release:** [0.1.0 research preview](https://github.com/nomanfindit/real-audio-PTT/releases). A local laboratory, not a production release.

## What works

- Real two-client audio through one LiveKit SFU.
- Server-enforced exclusive floor with fenced five-second leases.
- AMRE trend forecast, operation deadlines and encoder ceiling control.
- Reactive state machine with hysteresis and generation fencing.
- Automatic rejoin with capped, jittered backoff.
- JSON/CSV exports, seeded paired browser workloads and analysis tools.
- Unit tests for both cores, the floor service and the client, plus real-browser smoke tests.
- Container image and one-command Compose setup.

## What is not implemented

- Multipath and packet duplication.
- Per-packet deadline recovery.
- Offline local P2P.
- Priority and preemption.
- Regional routing.
- Native background services and iOS packaging.
- Production identity, enrollment and remote policy distribution.

## What has not been measured

Physical handover, mouth-to-ear latency, audible gaps, energy cost and the thesis hypotheses are all unvalidated. No Android or iOS device test has been completed.

## Next work

1. Authenticated membership and production-safe floor enforcement, including rejoin and token behaviour.
2. Physical Android tests with repeatable acoustic capture and real Wi-Fi/cellular transitions.
3. Reachable LAN-only signalling and media, and a direct WebRTC/P2P adapter.
4. Validated path cost estimates, route negotiation, talk-burst cutover and receiver deduplication.
5. Native concurrent-path probes and selective packet recovery within playout deadlines.
6. Background lifecycle integration, resource instrumentation and signed policy distribution.
7. Paired experiments, ablations, uncertainty analysis and literature review.

No dates are promised.

## Research targets (hypotheses, not results)

| Target | Value |
| --- | --- |
| Local PTT feedback | ≤ 30 ms |
| Healthy floor grant | ≤ 100 ms |
| p95 mouth-to-ear latency | ≤ 200 ms |
| Multipath handover interruption | ≤ 100 ms |
| p95 single-path recovery | ≤ 1 s |
| Session recovery | ≥ 99.9 % |

None of these has a measured result yet.

See the [changelog](https://github.com/nomanfindit/real-audio-PTT/blob/main/CHANGELOG.md) and [roadmap](https://github.com/nomanfindit/real-audio-PTT/blob/main/docs/guides/ROADMAP.md).
