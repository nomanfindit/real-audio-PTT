# Local validation record

Date: 27 November 2026. This record describes engineering checks, not thesis results.

- Reactive core: 6 tests passed, including elapsed-time hysteresis, stale generation fencing, outage gating, local lease expiry and retry calculations.
- Independent AMRE core: 7 tests passed, including forecast-before-threshold behavior, deadline expiry, capability gating, stale observation handling and eligible-route selection. Forecast traces in these unit tests are synthetic.
- Server floor: 6 tests passed, including 100 competing requests, stale releases, uncertain RPC recovery, blocked revocation, late grants and queued request deadlines.
- Flutter: static analysis and 3 tests passed; release web compilation passed.
- Real SDK browser smoke: two isolated Chrome clients through local LiveKit 1.13.11. Unauthorized publish was denied, decoded nonzero audio was observed, a competing floor request was rejected, server lease expiration revoked permission, stale release was fenced and signaling recovered after offline emulation. Fake microphone source, real media transport.
- Real Flutter paired workload: one SDK-baseline pair and one AMRE-enabled pair completed successfully, each with two isolated clients. Both recorded positive sender/receiver RTP bitrate and parsed JSON exports. AMRE path successfully applied its encoder limit. This is protocol validation with one pair, not a comparative performance conclusion.
- Acoustic analyzer: synthetic unit fixture with known delay and gap passed. No physical acoustic capture has been measured.
- Linux impairment helper: shell syntax checked; no Linux netem run performed on this Mac.

Android debug APK compilation passed after first-run SDK/dependency installation. This is separate from device testing. No Android/iOS physical handover, battery test, production authorization review, per-packet deadline scheduler, multipath duplicate recovery or proposed performance release gate has been validated.

Raw local test artifacts are under ignored `experiments/runs/`; browser smoke and benchmark scripts regenerate them. No audio recording is captured by these browser tests. Do not interpret local loopback transport RTT as mouth-to-ear delay.

Performance iteration: track stats requests now run concurrently; polling subtracts query runtime from its cadence and wakes on track subscription/unmute. Poll generation fencing cancels superseded schedules. Encoder downgrades are immediate, with a two-second stable recommendation required before upgrades. Two additional AMRE tests cover upgrade hold and oscillation. JSON/CSV exports include `statsQueryMs`, and talk-burst events include `startupMs`. These measurements are not mouth-to-ear latency.

Updated two-client Flutter smoke passed with the renderer served locally (`--no-web-resources-cdn`). One synthetic-microphone browser run measured 232 ms from PTT request to publication and 1.4 ms p95 stats-query time. These single-run engineering timings are not a before/after performance comparison or acoustic latency result. Web and Android debug builds passed; AMRE's 9 tests and Flutter's 3 tests passed. Browser harness explicitly focuses the transmitting client before holding PTT, consistent with lifecycle gating.

Recovery iteration: Flutter analysis, 3 app tests, web build and Android debug build passed. Recovery browser smoke passed with nonlocal HTTP requests blocked, initial session requests aborted, automatic rejoin after restoration, and explicit-stop cancellation. The local SFU now advertises loopback and enables loopback ICE candidates. Browser microphone permission is pre-granted with a fake input source. This does not constitute a physical internet/radio outage test, UDP impairment, or alternate-transport failover validation.
