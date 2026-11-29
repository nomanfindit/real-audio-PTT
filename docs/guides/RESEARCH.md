# Research protocol

## Question and current scope

Does proactive orchestration reduce audio interruptions and recovery time at an acceptable bandwidth/energy cost compared with standard SDK recovery? Current code provides a local single-SFU laboratory and planning primitives. It does not establish novelty or performance superiority.

## Models

Use the same media workload, floor service, device and trace for each comparison:

- SDK baseline: resilience policy disabled.
- Reactive NRM: resilience enabled, proactive forecasting disabled.
- Proactive AMRE: both enabled, with declared mode intent and settings.

Multipath and direct P2P comparisons must wait for working adapters. Do not count unsupported capability requests as executed actions.

## Reproducibility

Record commit, hardware, OS, SDK/server versions, configuration, trace ID, independent trial ID, pair ID and order-randomization seed. Export each trial before starting another connection. The browser runner's seed controls order only; it does not make WebRTC or real networks deterministic. Pair independent runs, randomize order and separate one-to-one/group and synthetic/physical-device results.

RTC RTT, loss and bitrate describe client-to-SFU media. Mouth-to-ear latency requires acoustic/shared-clock capture; concealment counters are proxies, not audible silence. Failed recovery must remain in failure statistics. Repeated samples within one trial are correlated and do not increase the independent trial count. Use a pilot and power analysis before choosing a final sample size.

## Running experiments

Follow [local testing](../LOCAL_TESTING.md) for the browser workloads, acoustic probe, isolated Linux NetEm helper and export analysis. The NetEm script assumes existing namespaces and is not a topology provisioner. CPU, energy, physical radio switching, seamless multipath and speech intelligibility need additional instrumentation.

## Data handling

No voice recording is enabled by default. Obtain consent and relevant ethics approval before participant studies. Keep raw recordings, tokens, device identifiers and unredacted telemetry outside the source repository. Share anonymized, consented datasets with separate provenance and licensing. Never commit ignored `experiments/runs` contents as evidence without reviewing them.
