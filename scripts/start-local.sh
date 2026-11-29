#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v livekit-server >/dev/null
[[ -d apps/reference_ptt/build/web ]] || { echo 'Run flutter build web in apps/reference_ptt first'; exit 1; }
[[ -d services/floor/node_modules ]] || (cd services/floor && npm ci)
livekit-server --dev --bind 127.0.0.1 --node-ip 127.0.0.1 --rtc.enable_loopback_candidate &
rtc_pid=$!
trap 'kill "$rtc_pid" 2>/dev/null || true' EXIT
for i in {1..30}; do
  if curl -fsS http://127.0.0.1:7880/ >/dev/null; then break; fi
  sleep .2
done
node services/floor/server.mjs
