#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for package in amre_core nrm_core; do
  (cd "packages/$package" && dart pub get && dart analyze && dart test)
done
(cd apps/reference_ptt && flutter pub get && flutter analyze && flutter test)
(cd services/floor && npm ci && npm test)
python3 -m unittest discover -s experiments/audio -v
bash -n scripts/start-local.sh scripts/check.sh experiments/netem/impair.sh
