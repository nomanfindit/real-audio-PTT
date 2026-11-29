# Contributing

Contributions, experiment reports and critical reviews are welcome.

## Good places to start

- Run the Compose setup on **Linux or Windows** and report the result.
- Try the lab on **two physical devices** over a LAN and document what was needed.
- Add a forecasting baseline (EWMA, slope alternatives) to AMRE with tests.
- Build a second media adapter.
- Run the Linux NetEm helper and report whether it behaves as documented.

## Workflow

1. Open an issue describing a concrete problem, the observed behaviour and your platform. Do not include tokens or recorded speech.
2. Branch from `main`. Keep policy code in `packages/amre_core` independent of Flutter and transport SDKs.
3. Add tests for behaviour changes, especially cancellation, stale events, expired floor grants and counter resets.
4. Run `./scripts/check.sh`. For RTC changes, also run the browser smoke tests from [Testing](Testing.md).
5. Open a pull request describing the change, the test evidence and remaining limitations.

## Conventions

- Format Dart with `dart format`.
- Keep Python utilities standard-library-only where practical.
- Preserve lockfiles; explain dependency upgrades and review their licences.
- Never label simulated or fake-microphone results as physical-device measurements.

## Releases

Pushing a `v*` tag runs the release workflow: it repeats the checks, builds the web client, publishes the container image to GitHub Packages and creates the GitHub release with notes from `CHANGELOG.md`.

## Security

Report vulnerabilities privately, not in a public issue. See [SECURITY.md](https://github.com/nomanfindit/real-audio-PTT/blob/main/SECURITY.md).

Contributions are accepted under Apache-2.0. The full guide is [CONTRIBUTING.md](https://github.com/nomanfindit/real-audio-PTT/blob/main/CONTRIBUTING.md).
