# SPDX-License-Identifier: Apache-2.0
"""Descriptive per-trial summaries from exported RTC manifests (stdlib only)."""
import argparse
import json
import math
from pathlib import Path


def quantile(values, q):
    if not values: return None
    values = sorted(values)
    pos = (len(values) - 1) * q
    low = math.floor(pos); high = math.ceil(pos)
    return values[low] + (values[high] - values[low]) * (pos - low)


def summarize(manifest):
    fields = ['rttMs', 'jitterMs', 'receiveLossPercent', 'sendBitrateBps', 'receiveBitrateBps']
    result = {'experimentId': manifest.get('experimentId'), 'mode': manifest.get('mode'), 'source': manifest.get('source'), 'statistics': {}}
    for field in fields:
        values = [s[field] for s in manifest.get('samples', []) if isinstance(s.get(field), (float, int)) and math.isfinite(s[field])]
        result['statistics'][field] = {'n': len(values), 'p50': quantile(values, .5), 'p95': quantile(values, .95), 'p99': quantile(values, .99)}
    result['errorEvents'] = sum(e.get('type') in ['error', 'sdk_disconnected'] for e in manifest.get('events', []))
    result['limitations'] = 'Samples within a trial are correlated. These are descriptive sample quantiles, not independent trials or confidence intervals. Errors are retained, not excluded.'
    return result


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__); p.add_argument('files', nargs='+', type=Path)
    args = p.parse_args()
    print(json.dumps([summarize(json.loads(path.read_text())) for path in args.files], indent=2))
