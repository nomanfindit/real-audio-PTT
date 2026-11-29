# SPDX-License-Identifier: Apache-2.0
"""Summarize independent paired browser runs; retain all failed-trial counts."""
import argparse
import json
import math
import random
from pathlib import Path
from summarize import quantile


def wilson(failed, total):
    if not total: return [None, None]
    z = 1.959963984540054
    p = failed / total
    den = 1 + z * z / total
    center = (p + z * z / (2 * total)) / den
    margin = z * math.sqrt(p * (1-p) / total + z * z / (4*total*total)) / den
    return [max(0, center-margin), min(1, center+margin)]


def analyze(path, seed=42):
    manifest = json.loads(path.read_text())
    result = {'scenario': manifest['scenario'], 'seed': seed, 'failures': {}, 'pairedReceiveBitrateBps': {}}
    by_pair = {}
    for trial in manifest['trials']:
        mode = trial['mode']
        group = result['failures'].setdefault(mode, {'total': 0, 'failed': 0})
        group['total'] += 1
        group['failed'] += not trial['passed']
        if not trial['passed']: continue
        exported = Path(trial['directory']) / 'flutter-receiver.json'
        data = json.loads(exported.read_text())
        values = [s['receiveBitrateBps'] for s in data['samples'] if isinstance(s.get('receiveBitrateBps'), (int, float))]
        if values:
            by_pair.setdefault(trial['pairId'], {})[mode] = sum(values)/len(values)
    for value in result['failures'].values():
        value['failureRate'] = value['failed']/value['total']
        value['wilson95'] = wilson(value['failed'], value['total'])
    paired = [p['nrm']-p['baseline'] for p in by_pair.values() if 'nrm' in p and 'baseline' in p]
    rng = random.Random(seed)
    bootstrap = [sum(rng.choice(paired) for _ in paired)/len(paired) for _ in range(2000)] if paired else []
    result['pairedReceiveBitrateBps'] = {'completeSuccessfulPairs': len(paired), 'totalPairs': manifest['pairs'], 'missingOrFailedPairs': manifest['pairs']-len(paired), 'meanDifferenceNrmMinusBaseline': sum(paired)/len(paired) if paired else None, 'bootstrap95': [quantile(bootstrap, .025), quantile(bootstrap, .975)] if len(paired) > 1 else [None, None]}
    result['limitations'] = 'Bandwidth comparison is conditional on complete successful pairs. Failure-rate intervals retain all trials. Pairs must be independent; this healthy-network protocol has no acoustic or physical handover outcomes. Small samples cannot establish performance hypotheses.'
    return result

if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__); p.add_argument('manifest', type=Path); p.add_argument('--seed', type=int, default=42)
    a = p.parse_args(); print(json.dumps(analyze(a.manifest, a.seed), indent=2))
