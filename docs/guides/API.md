# Local control API

The browser uses same-origin HTTP. This API is for loopback development, not a production authentication system. The room is currently fixed to `call10-lab`.

| Method and path | Request | Response |
| --- | --- | --- |
| GET `/api/health` | None | Development mode, room and configured LiveKit URL |
| POST `/api/session` | Empty body | Generated identity, room, SFU URL, LiveKit JWT and control bearer |
| POST `/api/floor/acquire` | Bearer auth; JSON `requestId`, optional `budgetMs` | Holder identity, fenced epoch, request ID and remaining lease milliseconds |
| POST `/api/floor/release` | Bearer auth; JSON `epoch` | `released: true`; stale releases are harmless |

Session bearers are carried in `Authorization: Bearer …`. Do not log or commit bearer/JWT values. Acquire accepts budgets of 50–5000 ms, defaulting to 1000 ms. The Flutter client requests its configured budget. A floor grant is a maximum five-second lease; it does not renew by repeating the same request ID. Release locally stops capture before requesting revocation. Server expiry and SFU RPC completion are not instantaneous packet cutoff guarantees.

Busy floor returns 409; expired request returns 408; invalid input returns 400; expired/unknown bearer returns 401; unavailable media operations return 503. The development issuer creates new identities for fresh joins; this is not authenticated production session continuity.

## Environment

| Variable | Development default | Meaning |
| --- | --- | --- |
| `HOST` | `127.0.0.1` | Control server bind address |
| `PORT` | `8080` | Control/web port |
| `LIVEKIT_URL` | `ws://127.0.0.1:7880` | Server-side SFU address |
| `LIVEKIT_PUBLIC_URL` | Same as server URL | Address returned to clients |
| `LIVEKIT_API_KEY` | `devkey` | Server API key |
| `LIVEKIT_API_SECRET` | `secret` | Server API secret |
| `LAB_URL` (Dart define) | `http://10.0.2.2:8080` on native | Client control URL; web uses current origin |

See `examples/local.env.example`. Loading environment variables does not provision LiveKit, TURN, TLS or firewall rules. For two physical devices, signaling and advertised media candidates must be reachable from both; loopback addresses only work on the same host.

## AMRE library example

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
// One observation is insufficient: plan observes instead of inventing a forecast.
```

Pass monotonic elapsed time consistently. `Deadline` is an operation/frame admission primitive, not an SDK packet scheduler. Capabilities default to unsupported; declaring a capability does not implement it. `selectRoute` expects authorized, ready candidates with measured normalized costs and generation fencing. See the package tests for forecast, deadline and eligibility examples.
