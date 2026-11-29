# Use Cases

These are proposed pilots, not existing customers or validated outcomes.

## 1. On-site operations with an unreliable internet uplink (recommended first pilot)

A warehouse, workshop or campus team whose devices reach an on-site media server over Wi-Fi. If the internet uplink fails but the LAN stays up, coordination should continue.

- **Exists today:** real SFU audio, exclusive floor leases, transport observations, retry, exports, a same-machine demonstration.
- **Gaps:** production membership, LAN/TLS configuration, multiple channels, physical Android validation.

## 2. Moving teams crossing Wi-Fi and cellular

A maintenance team moving between buildings and outdoors, keeping a channel usable as the device changes networks.

- **Exists today:** observations, forecast and deadline planning, interface hints, SDK recovery, fresh-join retries.
- **Gaps:** physical radio tests, path binding, standby adapters, receiver cutover, energy measurement, background execution.

## 3. Hybrid site and remote coordination

Local staff plus a remote supervisor. Local operation should survive an uplink failure, and remote participants should rejoin cleanly afterwards.

- **Exists today:** one local SFU and one floor authority.
- **Gaps:** regional routing, multi-site identity, partition semantics, consistent floor ownership across services.

## 4. Reusable resilience research

Researchers and developers comparing low-latency voice policies without replacing mature media protocols.

- **Exists today:** standalone AMRE, the reactive controller, a reference adapter, tests, workloads, exports and analysis tools.
- **Gaps:** stable versioned adapter contracts, trace replay, independent replication.

## Out of scope

Emergency services, certified mission-critical dispatch, medical coordination and safety interlocks need standards, procedures and independent assurance far beyond this prototype. The mode name *Critical* is a policy label, not a certification.

Full scenarios, pilot protocols and success criteria: [USE_CASES.md](https://github.com/nomanfindit/real-audio-PTT/blob/main/docs/research/USE_CASES.md).
