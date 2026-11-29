# Real-world use cases

These are proposed deployment and pilot scenarios, not existing customers or validated product outcomes. Call10 is the reference application; AMRE is the reusable orchestration research library. Research mode labels are not service guarantees.

## 1 On-site operations with an unreliable internet uplink

**Recommended first pilot:** a warehouse, workshop or campus operations team whose devices can reach an on-site media server over Wi-Fi/LAN. An internet outage is distinct from loss of the local network.

**Roles:** shift coordinator, operators and an on-site administrator. **Task:** coordinate short dispatch messages while avoiding overlapping speakers. **Deployment:** local control/floor service and local LiveKit SFU; all clients must reach their advertised addresses. A remote worker outside this LAN is a separate requirement.

**Workflow:** an operator joins an authorized channel, requests the floor, waits for transmit-ready feedback, speaks, and releases. Receivers play the current speaker. If the internet uplink fails but local paths remain reachable, communication should continue. If a device loses its Wi-Fi path, the app closes its transmit gate, indicates recovery, and requests fresh authorization after reconnection. Old speech is not replayed as live traffic.

**What exists:** real SFU audio, exclusive local floor leases, transport observations, retry, exports and a same-machine demonstration. **Pilot gaps:** production membership, LAN/TLS configuration and reachable ICE candidates, multiple channels, physical Android validation and operational administration. The current loopback launcher is not a multi-device deployment recipe.

**Pilot protocol:** begin with two Android devices and headphones on a controlled WLAN, then add a small declared group. Record hardware, AP configuration and server placement. Test healthy operation, uplink-only outage, Wi-Fi loss, SFU restart and competing floor requests separately. Verify media packets stay on the intended local path. Do not substitute browser offline emulation for unplugging the actual uplink.

**Success criteria:** no overlapping authorized floor holders in the declared tests; no transmit-ready indication while media authorization is absent; local audio continues during uplink-only loss; failure and recovery are clearly indicated. Choose acoustic latency and recovery thresholds before the pilot and report failures as well as successful trials. Existing numerical research targets are not established acceptance results.

**Value to test:** whether a local deployment can keep routine coordination usable without dependence on a public internet service. **Boundary:** losing the WLAN and having no other reachable path still stops communication; this implementation has no direct offline mesh or radio replacement.

## 2 Moving teams crossing Wi-Fi and cellular coverage

**Example setting:** a campus maintenance team moving between buildings and outdoor areas. **Task:** keep an active channel usable as the OS changes network interfaces. **Deployment:** media/control infrastructure reachable from both networks, usually a controlled TLS-hosted test deployment or routed VPN. A server accessible only inside the Wi-Fi LAN will not become cellular-reachable merely because the app detects cellular.

**Workflow:** monitor actual path quality, forecast deterioration, prepare a supported alternate path, validate authorization/readiness, then coordinate cutover. If all paths fail, pause transmission and resume with a new floor grant. Critical speech should only be duplicated after a real receiver deduplication design exists.

**What exists:** observations, forecast/deadline planning, interface hints, SDK recovery and fresh-join retries. **R&D gaps:** physical radio tests, path binding, standby adapters, cross-path readiness, receiver cutover, packet scheduling, energy measurement and supported background execution. A successful SDK reconnect is not proof of seamless handover.

**Pilot protocol:** compare default SDK, reactive NRM and proactive AMRE on paired repeatable movement/interface traces. Separate overlap and break-before-make cases. Measure acoustic gaps, first intelligible audio after failure, startup clipping, bytes and energy; include unrecovered sessions in failure statistics.

**Value to test:** whether earlier preparation reduces audible interruption enough to justify extra resource use. **Boundary:** simultaneous Wi-Fi/cellular access and usable native APIs must be demonstrated on each platform before multipath claims.

## 3 Hybrid site and remote coordination

**Example setting:** local operations staff with a remote supervisor. **Task:** preserve local channel operation when the uplink fails, while reconnecting remote participants after restoration. **Deployment goal:** on-site media plus a reachable regional service with explicit session/channel coordination.

**Workflow:** local participants keep using the on-site path. Remote participants receive an honest unreachable/reconnecting indication during an uplink partition. On restoration, membership and floor epochs are reconciled; buffered old speech is never presented as a current live message.

**What exists:** a single local SFU and one authority. **R&D gaps:** regional route selection, multi-site identity, partition semantics, duplicate suppression, session continuity and consistency of floor ownership across services. Regional placement alone does not solve split-brain authorization.

**Pilot protocol:** partition the site uplink while retaining the LAN; verify local continuity and remote isolation. Restore it and test duplicate joins, stale grants, concurrent requests and mismatched epochs. Define whether floor ownership is global or partition-local before implementing federation.

**Value to test:** graceful degradation with clear scope of reachability. **Boundary:** a global single-speaker guarantee and independent partition operation need a deliberately chosen consistency model; the current code implements neither federation nor partition-tolerant global floor control.

## 4 Reusable resilience research for other RTC applications

**Users:** researchers or developers evaluating low-latency voice policy. **Task:** compare orchestration policies without replacing mature media protocols. **Deployment:** isolated browser/device test clients, a self-hosted SFU, declared traces and reproducible manifests.

**Workflow:** supply monotonic observations and capability declarations to AMRE, evaluate bounded plans, execute only supported actions, export outcomes, then compare independent paired trials. The embedding application retains identity and media authorization responsibilities.

**What exists:** standalone pure-Dart policy, reactive controller, reference adapter, unit tests, browser workload, exports and analysis utilities. **Gaps:** stable versioned adapter contracts, trace ingestion/replay, alternative implementations and externally replicated experiments.

**Success criteria:** another developer can reproduce the setup and distinguish policy decisions from executed actions and measured outcomes. Unsupported adapters must remain explicit, with no synthetic values labeled as real measurements.

## Use cases outside the present scope

Emergency services, certified mission-critical dispatch, medical coordination and safety interlocks require standards, operational procedures and independent assurance beyond this prototype. Infrastructure-free mesh, cellular radio control and guaranteed communication without any reachable peer/relay are not current capabilities. Do not use mode names such as Critical as a substitute for those validations.

## Selecting the first deployment

Choose scenario 1 first because it isolates uplink independence from the substantially harder problems of radio handover and federation. Complete physical LAN and acoustic tests before expanding to scenario 2. Treat scenario 3 as a separate distributed-systems workstream. Use scenario 4 throughout so results can be reproduced outside the original developer environment.
