# Call10 reference PTT

Real LiveKit audio and server-authoritative local floor control, with baseline, reactive and experimental AMRE policies. The synthetic state-machine lab is a separate tab.

Build with `flutter pub get` and `flutter build web --no-web-resources-cdn`, then start the control/SFU services from the repository root. See [local testing](../../docs/LOCAL_TESTING.md) and [architecture](../../docs/ARCHITECTURE_V2.md).

The browser connects to the same-origin API. Android uses the `LAB_URL` compile-time setting (default Android-emulator host at `http://10.0.2.2:8080`). Actual Wi-Fi/cellular handover and physical audio measurements require the setup described in the testing guide.
