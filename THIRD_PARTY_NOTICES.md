# Third-party dependencies

Apache-2.0 applies to original project code. It does not relicense Flutter, LiveKit, WebRTC, platform tools or transitive dependencies. No networking/media implementation has been forked into the original policy library.

`third_party/dependencies.json` records the installed Dart/npm package names, versions, available declared npm licenses and copied license/notice texts in `third_party/licenses`. It is a development-environment snapshot, not a complete binary SBOM or a legal certification. Authoritative resolution is in the committed Pub/npm lockfiles. Dart entries retain full license text rather than inferred SPDX labels; Flutter SDK components without pubspec versions are marked `sdk`.

Regenerate with `python3 scripts/collect-licenses.py` after installing dependencies. Review inventory changes on every dependency upgrade. Generated Android/web platform assets originate from Flutter's application template. Flutter's BSD license is included through its installed SDK packages. External LiveKit Server, Chrome, Android SDK, Java, Gradle, operating systems and native components bundled by toolchains require separate review when distributing binaries. Source archives do not include those external binaries.

Before a binary release, produce a target-specific SBOM and retain all required notices, including native WebRTC and media codec dependencies. The dependency snapshot is not a claim that this step has been completed.
