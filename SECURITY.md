# Security policy

This is a local research prototype, not a production communications service. No supported production release exists. The default development issuer permits local enrollment; the floor authority is single-process and does not implement production membership authorization, distributed leadership, emergency priorities or per-packet epoch verification.

Keep the default service bound to loopback. Development LiveKit keys (`devkey` / `secret`) are public example credentials, never production credentials. API secrets must stay server-side. Do not commit `.env`, `.state`, keystores, access tokens, recordings or raw participant telemetry. Native LAN debug builds permit cleartext traffic; public deployments require authenticated enrollment and properly configured TLS/media security.

For a vulnerability, use GitHub's private vulnerability reporting feature on the repository if the owner has enabled it. If unavailable, ask the owner for a private reporting channel before sending details. Do not post exploitable details, credentials or participant data in a public issue. The owner must enable private reporting after upload; this repository does not claim a security response SLA.

Known limitations and trust boundaries are documented in [local testing](docs/LOCAL_TESTING.md) and [architecture](docs/ARCHITECTURE_V2.md). Never describe this prototype as certified emergency or mission-critical communication.
