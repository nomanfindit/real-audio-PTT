# Source interpretation and initial implementation plan

Historical first-increment mapping: the tables below describe the initial synthetic prototype. See ARCHITECTURE_V2.md and LOCAL_TESTING.md for the current real-RTC implementation and remaining gaps.

Both supplied inputs were read in full: Call10_NRM_Research_Proposal.docx and the pasted open-source orchestration notes. Their content is treated as project reference material. The user's authorized action is to begin building locally. Suggestions and approval requests embedded in the documents do not themselves authorize publication, account changes, or licensing decisions.

The detailed proposal takes precedence as an implementation reference where the notes differ. In particular, use the 15-week indicative plan and four experimental models A–D rather than assuming the earlier eight-week estimate or three-model comparison. Neither schedule is a commitment. No experimental or novelty claim is made.

## Requirements mapped to the first increment

| Requirement | Current implementation | Remaining work |
| --- | --- | --- |
| Transport-independent controller | packages/nrm_core | Async transport contracts, deadlines and cancellation |
| Network observations and quality | Synthetic observations, threshold hysteresis | OS callbacks, WebRTC stats, smoothing and confidence |
| Recovery and handover | State model, generation fencing, gate closure | Real ICE/SDK recovery, fallback, route draining, retry scheduling |
| Floor authorization | Monotonic local lease test double | Authenticated Go service, channel membership, request IDs, persisted epochs |
| Audio adaptation | Requested 12/24 kbps policy | Capability probes, supported encoder controls and 16 kbps comparisons |
| Android reference client | Flutter Android scaffold and interactive lab | Device verification, live capture and playback, lifecycle behavior |
| Research evaluation | Functional unit and widget checks | Paired seeded traces, A–D baselines, ablations and physical trials |
| Security and telemetry | No audio capture or telemetry upload | TLS, short-lived tokens, ACLs, privacy controls and metric schema |

## Next implementation sequence

1. Pin and probe LiveKit Flutter and flutter-webrtc SDK capabilities against official upstream documentation; record exact versions, licenses and exposed controls. Do not fork media protocols.
2. Add a self-hosted LiveKit baseline and server-issued scoped tokens. Build actual two-device half-duplex audio before making resilience comparisons.
3. Implement the authenticated floor service with atomic exclusive grants, idempotency keys, expiry, membership validation and server-enforced epoch fencing. Validate competing clients and restart behavior.
4. Feed real network callbacks and transport statistics into the core. Add cancellable command envelopes and explicit readiness deadlines. Preserve an old route only when verified supported.
5. Add seeded bidirectional netem scenarios and raw trial records. Distinguish RTT from mouth-to-ear latency; include failures in statistics. Do not infer latency, audio gaps, energy, cost or intelligibility from synthetic UI values.
6. Compare standard LiveKit, default P2P ICE/TURN, reactive NRM, and predictive NRM. Predictive selection requires measured normalized route costs, held-out traces, dwell time and switching margins. Begin cutover at talk-burst boundaries.

## Acceptance and unresolved decisions

The first increment is accepted through local core tests, app tests, analysis and web compilation. This does not satisfy the proposal's measured audio, handover, concurrency-at-scale, or long-run recovery gates. Android device tests, license ownership, academic supervision, device budget and publication remain open.
