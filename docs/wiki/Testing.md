# Testing

## Everything at once

```sh
./scripts/check.sh
```

This runs the Dart package tests and analysis, the Flutter analysis and tests, the floor service tests, the acoustic analyzer tests and shell syntax checks. CI runs the same script on every push and then builds the web client.

## By component

| Component | Command |
| --- | --- |
| AMRE core | `(cd packages/amre_core && dart test)` |
| Reactive core | `(cd packages/nrm_core && dart test)` |
| Floor service | `(cd services/floor && npm test)` |
| Flutter client | `(cd apps/reference_ptt && flutter analyze && flutter test)` |
| Acoustic analyzer | `python3 -m unittest discover -s experiments/audio -v` |

## Real-browser smoke tests

These need a running lab (any option from [Getting Started](Getting-Started.md)) and installed Chrome. They use Playwright with a synthetic microphone; the media still travels over real WebRTC through the SFU.

```sh
cd services/floor
npm ci
LAB_URL=http://127.0.0.1:8080 node test/rtc-smoke.mjs
LAB_URL=http://127.0.0.1:8080 node test/flutter-smoke.mjs
LAB_URL=http://127.0.0.1:8080 node test/recovery-smoke.mjs
```

| Test | Verifies |
| --- | --- |
| `rtc-smoke` | Decoded non-zero audio, unauthorized publish denied, exclusive floor, stale release fenced, lease revocation, signalling reconnect |
| `flutter-smoke` | The real Flutter client publishes, both sides measure RTP bitrate, the encoder limit applies, exports parse |
| `recovery-smoke` | Automatic rejoin after the session endpoint is restored, and that Disconnect cancels retries |

Results are written to the ignored `experiments/runs/` directory.

## What these tests do not show

- They do not measure speaker-to-ear latency.
- Browser offline emulation tests signalling recovery, not a real radio switch or UDP impairment.
- A fake microphone is not a physical-device measurement.

The history of what has been checked, and its limits, is in the [validation record](https://github.com/nomanfindit/real-audio-PTT/blob/main/docs/VALIDATION.md).
