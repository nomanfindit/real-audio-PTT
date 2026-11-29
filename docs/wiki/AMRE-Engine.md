# AMRE Engine

The **Adaptive Multipath Resilience Engine** lives in `packages/amre_core`. It is pure Dart and knows nothing about Flutter, LiveKit or sockets. You give it timestamped observations and a deadline; it returns a plan.

## Minimal example

```dart
import 'package:amre_core/amre_core.dart';

final policy = AmrePolicy(mode: OperatingMode.performance);
policy.add(NetworkPoint(
  at: const Duration(milliseconds: 250), rttMs: 80, lossPercent: 0,
));
final plan = policy.evaluate(
  now: const Duration(milliseconds: 250),
  deadline: const Deadline(
    createdAt: Duration.zero, budget: Duration(milliseconds: 1000),
  ),
);
// plan.action == AmreAction.observe: one observation is not enough to forecast.
```

Pass **monotonic elapsed time** consistently for `at` and `now`.

## Building blocks

| Type | Purpose |
| --- | --- |
| `NetworkPoint` | One observation: time, optional RTT in ms, optional loss in percent |
| `Deadline` | A creation time and a budget; `expired`, `remaining`, `canArrive` |
| `Capabilities` | What the transport can do: warm standby, packet duplication, deadline packet drop, local offline P2P. All default to `false` |
| `AmrePolicy` | Holds recent observations and produces plans |
| `AmrePlan` | The action, the reason, predictions and any unavailable intents |
| `RouteCandidate` / `selectRoute` | Eligibility filtering and cost scoring across candidate routes |

## Actions

| `AmreAction` | When |
| --- | --- |
| `observe` | No actionable risk, or not enough fresh data |
| `protectAudio` | The forecast exceeds the budget and the risk persisted for the dwell time |
| `recoverNow` | The caller reported a hard transport failure |
| `expire` | The deadline is exhausted; discard stale work |

## How the forecast works

AMRE fits a straight-line trend to recent observations and projects RTT and loss forward.

| Parameter | Default |
| --- | --- |
| Forecast horizon | 750 ms (never beyond the deadline) |
| RTT budget | 150 ms |
| Loss budget | 3 % |
| Dwell before acting | 250 ms |
| Observation window | 4 s, at most 100 points |

A forecast is produced only with at least four observations spanning 500 ms, the newest no older than one second. The fit/support score must reach 0.5 before a prediction counts as risk.

> The score is a heuristic, not a calibrated failure probability. RTT is a transport signal, not mouth-to-ear latency. There is no trained model and no validated improvement claim.

## Modes are intents

| Mode | Preference | What runs today |
| --- | --- | --- |
| Eco | Avoid extra paths; weight energy and data higher | Single SFU path, audio protection |
| Performance | Prepare a warm fallback when supported | Audio protection; standby reported unsupported |
| Critical | Duplicate critical packets when supported | Audio protection; duplication and standby reported unsupported |

When a mode wants something the adapter has not declared, the plan lists it in `unavailable` instead of pretending it happened. Declaring a capability does not implement it.

## Route selection

`selectRoute` drops candidates that are unauthorized, not ready, from a stale generation, or unable to arrive before the deadline (with a 20 ms safety margin). It scores the rest:

```
score = latency + gap × (3 if critical else 2)
      + energy × (2 if eco else 0.5)
      + bandwidth × (2 if eco else 0.5)
      + switching penalty (0.15 unless it is the current route)
```

Costs must be normalized against measured baselines. These are tested planning primitives; real multi-route measurements are not integrated yet.

## The reactive companion: `nrm_core`

`packages/nrm_core` is the reactive state machine. It degrades after poor conditions persist for a window (750 ms in the lab defaults), recovers after a longer stable window (2000 ms), and uses generation fencing so superseded events are ignored. AMRE can act before this controller reaches its degraded state.

## Running the tests

```sh
(cd packages/amre_core && dart pub get && dart test)
(cd packages/nrm_core && dart pub get && dart test)
```
