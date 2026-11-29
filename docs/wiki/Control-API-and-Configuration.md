# Control API and Configuration

The browser talks to the floor service over same-origin HTTP. This API is for loopback development; it is not a production authentication system.

## Endpoints

| Method and path | Request | Response |
| --- | --- | --- |
| `GET /api/health` | None | Mode, room and configured LiveKit URL |
| `POST /api/session` | Empty body | Identity, room, SFU URL, LiveKit JWT and control bearer |
| `POST /api/floor/acquire` | Bearer; JSON `requestId`, optional `budgetMs` | Holder identity, epoch, request ID, remaining lease ms |
| `POST /api/floor/release` | Bearer; JSON `epoch` | `released: true` |

Send the bearer as `Authorization: Bearer …`. `budgetMs` is an integer from 50 to 5000 and defaults to 1000. Never log or commit bearer or JWT values.

## Status codes

| Code | Meaning |
| --- | --- |
| 400 | Invalid input |
| 401 | Unknown or expired session bearer |
| 403 | Cross-origin request denied |
| 408 | Request or grant deadline expired |
| 409 | Floor busy |
| 503 | A LiveKit operation failed |

## Try it with curl

```sh
curl -s http://127.0.0.1:8080/api/health
```

```sh
curl -s -X POST http://127.0.0.1:8080/api/session
```

Session bearers last 30 minutes and are scoped to one generated participant. LiveKit tokens last 10 minutes.

## Environment variables

| Variable | Default | Meaning |
| --- | --- | --- |
| `HOST` | `127.0.0.1` (`0.0.0.0` inside the container) | Bind address |
| `PORT` | `8080` | Web and control port |
| `LIVEKIT_URL` | `ws://127.0.0.1:7880` | SFU address used by the service |
| `LIVEKIT_PUBLIC_URL` | Same as `LIVEKIT_URL` | SFU address returned to clients |
| `LIVEKIT_API_KEY` | `devkey` | Server API key |
| `LIVEKIT_API_SECRET` | `secret` | Server API secret |
| `LAB_URL` (Dart define) | `http://10.0.2.2:8080` on native | Client control URL; web uses its own origin |

`devkey` / `secret` are LiveKit's public example credentials. Never use them outside local development. An example file is at `examples/local.env.example`.

## Security boundary

Keep the service on loopback. A deployment beyond localhost needs authenticated enrollment, TLS and proper media security, none of which this prototype provides. Read [SECURITY.md](https://github.com/nomanfindit/real-audio-PTT/blob/main/SECURITY.md) first.
