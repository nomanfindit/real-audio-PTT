# Contributing

Call10 is an experimental RTC laboratory. AMRE is the independent policy library. Start with [README](README.md), [architecture](docs/ARCHITECTURE_V2.md), and [research protocol](docs/guides/RESEARCH.md).

1. Open an issue describing a concrete problem, observed behavior and platform. Do not include access tokens or recorded speech.
2. Branch from the default branch. Keep policy code in `packages/amre_core` independent of Flutter and transport SDKs.
3. Add tests for behavioral changes, especially cancellation, stale events, expired floor grants and packet/stat counter resets.
4. Run `./scripts/check.sh`. For RTC changes, also run the browser smoke tests against a local SFU.
5. Submit a pull request describing the behavior change, test evidence and remaining limitations.

Use `dart format` for Dart. Keep Python utilities standard-library-only when practical. Preserve dependency lockfiles; explain dependency upgrades and review licenses. Avoid unrelated formatting changes. Never label simulated observations or browser fake-microphone tests as physical-device measurements.

Contributions are accepted under Apache-2.0, as described in LICENSE. Retain existing third-party notices. No contributor agreement or sign-off requirement is currently imposed.
