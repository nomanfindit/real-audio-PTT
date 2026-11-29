# Research roadmap

## Implemented foundation

- Independent AMRE planning and reactive state controller.
- Flutter/LiveKit real audio with local leased publishing permissions.
- Real RTC measurements, exports, cancellation and retry behavior.
- Forecast/deadline experiments, browser workloads and acoustic-analysis utilities.

## Next work

1. Authenticated membership and production-safe floor enforcement, including rejoin/token behavior.
2. Physical Android tests with repeatable acoustic capture and actual Wi-Fi/cellular transitions.
3. Reachable LAN-only signaling/media deployment and direct WebRTC/P2P adapter.
4. Validated path cost estimates, route negotiation, talk-burst cutover and receiver deduplication.
5. Native concurrent-path capability probes and selective packet recovery within playout deadlines.
6. Background lifecycle integration, resource instrumentation and signed policy distribution.
7. Paired experiments, ablations, uncertainty analysis and literature review.

No dates are promised. Local feedback ≤30 ms, healthy floor ≤100 ms, p95 mouth-to-ear ≤200 ms, multipath interruption ≤100 ms, p95 single-path recovery ≤1 s and session recovery ≥99.9% are proposed research targets, not established capabilities or release guarantees.
