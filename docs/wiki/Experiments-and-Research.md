# Experiments and Research

## The research question

Does proactive orchestration reduce audio interruptions and recovery time, at an acceptable bandwidth and energy cost, compared with standard SDK recovery? The repository provides the laboratory to ask this. It does not yet answer it.

## Three configurations to compare

| Configuration | Resilience policy | AMRE forecasting |
| --- | --- | --- |
| SDK baseline | Off | Off |
| Reactive NRM | On | Off |
| Proactive AMRE | On | On |

Use the same media workload, floor service, device and network trace for each. Multipath and P2P comparisons must wait for working adapters.

## Paired browser workload

```sh
LAB_URL=http://127.0.0.1:8080 node services/floor/test/benchmark.mjs 100 42
```

The first argument is the number of pairs and the second is the seed for trial order. Results and failures are kept per pair and mode under `experiments/runs/`. The seed controls order only; it does not make WebRTC or a real network deterministic.

## Exports

Every trial can be exported from the client as JSON (events and measurements) or CSV (measurements). Exports carry a versioned manifest, the selected settings, trial IDs, monotonic timestamps, SDK versions and real RTC samples. Missing measurements stay empty. The client keeps the latest 10,000 events and samples.

## Analysis tools

| Tool | Use |
| --- | --- |
| `experiments/analysis/summarize.py trial.json` | Descriptive P50/P95/P99 from one export |
| `experiments/analysis/benchmark_summary.py <manifest.json>` | Failure rates with Wilson 95% intervals and a seeded bootstrap interval for the per-pair bitrate difference |
| `experiments/audio/probe.py generate` / `analyze` | Acoustic tone probe for onset delay and missing-tone intervals |
| `experiments/netem/impair.sh` | Seeded Linux NetEm impairment inside a dedicated network namespace |

## Measuring real acoustic latency

```sh
python3 experiments/audio/probe.py generate /tmp/call10-probe.wav
python3 experiments/audio/probe.py analyze capture.wav --threshold 0.02
```

Play the probe into the transmitting device during an active grant. Record the source on the left channel and the receiving speaker on the right with **one shared-clock stereo recorder**. The analyzer reports onset delay and gaps at 10 ms resolution.

## Network impairment (Linux only)

```sh
sudo ip netns exec sender ./experiments/netem/impair.sh veth0 apply 150 30 5 128 42
sudo ip netns exec sender ./experiments/netem/impair.sh veth0 clear
```

Apply it in both endpoint namespaces for bidirectional shaping. The script refuses to run in the host namespace and does not run on macOS. It has been syntax-checked only; no Linux impairment run has been performed yet.

## Rules for honest results

- Samples within one trial are correlated; they are not independent trials.
- Failed recoveries stay in the failure statistics.
- RTC RTT, loss and bitrate describe the client-to-SFU leg, not mouth-to-ear latency.
- Run a pilot and a power analysis before choosing a sample size.
- Never label simulated or fake-microphone data as a physical-device measurement.

## Data handling

No voice is recorded by default. Get consent and any required ethics approval before participant studies, and keep recordings, tokens and raw telemetry out of the repository.

More: [research protocol](https://github.com/nomanfindit/real-audio-PTT/blob/main/docs/guides/RESEARCH.md) and [R&D scope](https://github.com/nomanfindit/real-audio-PTT/blob/main/docs/research/RND_SCOPE.md).
