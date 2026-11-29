# Troubleshooting and FAQ

## Troubleshooting

**The page loads but Join fails or stays reconnecting.**
The browser cannot reach the SFU address it was given. Check `curl http://127.0.0.1:8080/api/health` and that `LIVEKIT_PUBLIC_URL` is an address your browser can reach (for the local lab, `ws://127.0.0.1:7880`).

**The lab container exits immediately.**
The service needs LiveKit at startup. With Compose it restarts until LiveKit is ready. With `docker run`, start LiveKit first and check `LIVEKIT_URL`.

**I hear nothing in the second tab.**
Press **Enable speaker playback**; browsers block autoplay until you interact with the page. Check that the first tab shows *MICROPHONE LIVE* while you hold the button.

**The first press does nothing.**
The microphone permission prompt can take longer than the startup budget. Grant permission, release, and press again. No speech is buffered while waiting.

**The talk button says the floor is busy.**
Another client holds the floor. Leases last at most five seconds.

**Port 8080 or 7880 is already in use.**
Stop the other process, or change the published ports. The SFU's media ports must be the same inside and outside the container.

**`start-local.sh` exits straight away.**
It requires `livekit-server` on your `PATH` and an existing `apps/reference_ptt/build/web`. Build the web client first.

**Audio howls or echoes.**
Two tabs on one machine share speakers and microphone. Use headphones.

**It does not work from my phone.**
The default setup is loopback only. A second physical device needs a reachable SFU, a reachable control endpoint and normally HTTPS for microphone access. See [local testing](https://github.com/nomanfindit/real-audio-PTT/blob/main/docs/LOCAL_TESTING.md#two-device-setup).

## FAQ

**Is this ready for production?**
No. It is a research preview with open local enrollment and a single-process floor authority.

**Does it do multipath?**
Not yet. AMRE can plan for it, but the only adapter is a single LiveKit SFU path, and unsupported actions are reported as unsupported.

**Is audio recorded?**
No. Nothing records voice by default, and the browser tests capture no audio.

**Can I use AMRE without the rest?**
Yes. `packages/amre_core` is pure Dart with no Flutter or network dependencies. See [AMRE Engine](AMRE-Engine.md).

**Why LiveKit?**
It is an open-source SFU that runs locally and exposes server-side publishing permissions, which is what the floor authority needs.

**Which platforms are supported?**
The web client is the tested path. An Android scaffold builds in debug, but no physical device test has been completed. iOS packaging is not implemented.

**Can I use this for emergency or safety communication?**
No. See the out-of-scope section in [Use Cases](Use-Cases.md).

**What licence is it under?**
Apache-2.0 for original code. Dependencies keep their own licences.
