# R&D scope and evaluation agenda

## Objective

Determine when deadline-aware, predictive orchestration improves real PTT communication relative to default recovery, and quantify the conditions where its extra complexity, bandwidth or energy is not justified. Novelty and benefit must be established through literature review and experiments; combining known mechanisms is not automatically a novel contribution.

## Research workstreams

| Workstream | Research question | Implementation experiment | Evidence and exit gate |
| --- | --- | --- | --- |
| Local reachability | Can local PTT continue during loss of the internet uplink? | On-site SFU, LAN-scoped auth, verified candidate addresses | Physical uplink outage while LAN remains connected; acoustic continuity and packet-path evidence |
| Prediction | Does a forecast improve preparation versus a reactive threshold? | Trend baseline, EWMA/slope alternatives, optional trained models | Held-out traces; lead time, false alarms, missed deterioration, recovery/gap impact |
| Deadline policy | Which operations remain useful under a finite speech budget? | Floor/startup deadlines first; later receiver playout-aware recovery | Late-work suppression, startup clipping and intelligibility, with command deadlines separate from frame deadlines |
| Transport contracts | Can policies remain independent of SDK/platform details? | Versioned adapter commands, cancellation, correlation IDs, capability reports | Contract tests, stale-generation rejection, and a second actual adapter |
| Standby and cutover | Is preparation worth its cost, and when can it safely commit? | Burst-boundary switching before mid-burst coordination | Gap/duplicate measurements, failure accounting, energy and bytes per minute |
| Multipath protection | Which frames should be protected across independent paths? | Native path probes; selective duplication only with receiver sequence/epoch coordination | Correlated/independent path impairment, dedup correctness and resource tradeoff |
| Floor consistency | How should authority behave during partition, priority and rejoin? | Authenticated membership, persistent fencing, explicit partition policy | Concurrent requests, restart, stale token and delayed RPC tests; no unauthorized grant |
| Platform lifecycle | How do foreground/background and OS suspension affect policy? | Android-first lifecycle instrumentation, later iOS/web comparisons | Physical device traces and platform-specific limitations; no cross-platform generalization without evidence |
| Reproducibility | Can an independent group reproduce the comparison? | Versioned traces/manifests, pinned dependencies, documented analysis | Fresh-environment reproduction, trace provenance and auditable failure retention |

## Comparative design

Use matched workloads and floor semantics for three implemented configurations: default LiveKit SDK recovery, reactive NRM, and proactive AMRE. Add warm standby or duplication arms only after those paths truly execute. Separate one-to-one from group trials, LAN-only from routed/cloud tests, and browser fake-microphone tests from physical audio capture.

Randomize paired trial order on the same impairment trace and device setup. Keep training/tuning traces separate from evaluation traces. Run a pilot, estimate variance, then perform power analysis to choose the final number of independent pairs. Hundreds of correlated samples from one connection are not hundreds of trials.

Ablations should disable forecast, deadline gate, hysteresis, standby and duplication individually where implemented. Preserve the same codec, server placement, floor mechanism, audio source and trace when attributing a change to one component.

## Scenario matrix

| Dimension | Pilot conditions to declare |
| --- | --- |
| Reachability | Healthy, internet uplink unavailable with LAN retained, no reachable route, server unavailable |
| Delay/jitter | Multiple fixed levels plus time-varying congestion traces |
| Loss | Independent and burst profiles, with explicit seeds and direction |
| Capacity | Bandwidth caps and background load; do not conflate link capacity with measured RTP bitrate |
| Handover | Wi-Fi/cellular both directions, overlap and break-before-make |
| Session | First join, reconnect exhaustion, server restart, token/lease expiry, rapid cancel/rejoin |
| Floor | Concurrent requests, abandoned grants, delayed/reordered RPCs, authorized priority when supported |
| Scale/lifecycle | Declared participant counts, foreground/background, screen off and OS suspension |

Linux NetEm changes must apply in both declared directions and isolated namespaces. Actual interface transitions remain necessary: emulated latency/loss cannot reproduce modem behavior or OS policy. Record where an experiment is not possible rather than silently substituting a synthetic result.

## Measurement model

Primary outcomes are acoustic mouth-to-ear latency, audible interruption duration and time from path failure to first intelligible recovered audio. Also record clipped initial speech, duplicates, floor delay, session failure, false transmit-ready events, bandwidth and energy. CPU/memory and subjective intelligibility are additional instrumented outcomes, not values inferred from RTT.

Timestamp local events on monotonic clocks. End-to-end timing needs shared-clock/acoustic acquisition or independently validated clock synchronization. Distinguish signal-reconnected, transport-ready and audible-recovered timestamps. Correlate each with trial, session, route generation and floor epoch.

Report distributions and P50/P95/P99, paired effect sizes and uncertainty intervals across independent trials. Declare timeouts/censoring and report failure rates with intervals. Do not remove failed trials from recovery claims. Model correlated samples, multiple comparisons, device variability and false-alarm costs explicitly.

## Deliverables by stage

1. **Reproducible local baseline:** fresh checkout, real two-device LAN audio, authenticated floor, acoustic measurement and clear uplink/no-route tests.
2. **Validated policy experiment:** trace ingestion, held-out evaluation, proactive/reactive ablation, complete failures and resource costs.
3. **Transport extension:** actual second adapter, validated path readiness, coordinated cutover and contract tests.
4. **Native multipath prototype:** demonstrated concurrent routes, frame identity/deduplication, playout deadlines and measured energy cost.
5. **Research release:** literature matrix, methods, anonymized permitted datasets, scripts, limitations, target-specific binary SBOM and independent reproduction.

Each stage depends on evidence from the previous one. No calendar or performance guarantee is implied.

## Explicit research limits

The current runtime has one SFU adapter. Mode intent does not create standby or multipath. The predictor's support score is a heuristic, not a calibrated outage probability. Operation expiry is implemented; per-packet retransmission expiry is not. The floor server is a local development authority. Native background reliability, production auth, offline P2P and regional federation remain unfinished.

Keep these limits visible in publications, demos and GitHub releases. Performance targets are hypotheses until the declared experiments establish them.
