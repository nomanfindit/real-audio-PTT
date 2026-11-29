# Floor Control

In push-to-talk, the **floor** is the right to speak. `services/floor` is a small Node.js service that owns it for the single lab room `call10-lab`, and enforces it at the SFU rather than trusting clients.

## Guarantees in the local lab

- **One holder at a time.** Requests are processed strictly one after another.
- **Leases expire.** A grant lasts at most five seconds, measured from before the SFU call so a slow grant cannot extend it.
- **Fenced epochs.** Every grant has a monotonically increasing epoch, persisted to disk. A release with an old epoch does nothing.
- **Fail closed.** If revoking the previous speaker at the SFU fails, nobody else is granted the floor until it succeeds.
- **Deadlines.** A request that waited past its budget is rejected (408) instead of being granted late.

## Lifecycle

```mermaid
stateDiagram-v2
  [*] --> Free
  Free --> Granted: acquire, SFU allows publish
  Granted --> Free: release with matching epoch
  Granted --> Free: lease expires, SFU revokes publish
  Granted --> Granted: same identity and requestId repeats
  Free --> Free: stale release ignored
```

| Situation | Result |
| --- | --- |
| Floor free | Grant with a new epoch |
| Floor held by someone else | `409 Floor busy` |
| Same identity repeats the same `requestId` | Same grant returned; the lease is not renewed |
| Request budget expired in the queue | `408` |
| SFU grant took longer than the budget | Permission revoked, `408` |
| SFU call failed | Revoke first, then report `503` |

## How enforcement works

Clients join with a token that allows subscribing but **not** publishing. On a grant the service updates that participant's LiveKit permissions to allow the microphone source, and removes it again on release or expiry. An expiry check runs every 100 ms.

On restart the service removes all participants from the lab room, which invalidates any earlier publish grants.

## Limits

This is a development authority, not a production authorization model:

- Session enrollment is open on the local machine.
- State is in one process; there is no leader election.
- First acquirer wins; there is no priority or preemption.
- There is no per-packet epoch verification, and lease expiry is not an instantaneous packet cutoff.

See [Control API and Configuration](Control-API-and-Configuration.md) for the HTTP interface.
