# SPDX-License-Identifier: Apache-2.0
"""Shared-clock acoustic test utilities. No speech-quality or novelty claims."""
import argparse
import array
import json
import math
import wave


def tone(path, seconds=3, rate=48000):
    # Play into the sender's microphone while holding a valid floor grant.
    samples = array.array('h', (int(6000 * math.sin(2 * math.pi * 997 * i / rate)) if .5 <= i / rate < seconds - .5 else 0 for i in range(int(seconds * rate))))
    with wave.open(str(path), 'wb') as w:
        w.setparams((1, 2, rate, 0, 'NONE', 'not compressed'))
        w.writeframes(samples.tobytes())


def analyze(path, threshold=.02, frame_ms=10):
    # One stereo recorder captures reference speaker (left) and remote speaker
    # (right) on the SAME acquisition clock. Separate unsynchronized files fail.
    with wave.open(str(path), 'rb') as w:
        if w.getnchannels() != 2 or w.getsampwidth() != 2:
            raise ValueError('Expected shared-clock stereo signed 16-bit PCM WAV')
        rate = w.getframerate()
        samples = array.array('h', w.readframes(w.getnframes()))
    frames = max(1, rate * frame_ms // 1000)
    channels = [samples[0::2], samples[1::2]]
    active = [[math.sqrt(sum((v / 32768) ** 2 for v in ch[i:i+frames]) / len(ch[i:i+frames])) >= threshold for i in range(0, len(ch), frames)] for ch in channels]
    if not any(active[0]) or not any(active[1]):
        raise ValueError('No reference or received tone detected; count as a failed trial')
    ref_start, rx_start = active[0].index(True), active[1].index(True)
    delay = rx_start - ref_start
    if delay < 0:
        raise ValueError('Received onset precedes reference; verify channels and isolation')
    gaps, length = [], 0
    # Only the expected active reference region counts; silence is not loss.
    for i, expected in enumerate(active[0]):
        missing = expected and (i + delay >= len(active[1]) or not active[1][i + delay])
        if missing:
            length += 1
        elif length:
            gaps.append(length * frame_ms)
            length = 0
    if length:
        gaps.append(length * frame_ms)
    return {'schemaVersion': 1, 'source': 'shared-clock-acoustic-capture', 'onsetLatencyMs': delay * frame_ms, 'toneInterruptionTotalMs': sum(gaps), 'toneInterruptionMaxMs': max(gaps, default=0), 'resolutionMs': frame_ms, 'thresholdRms': threshold, 'sampleRate': rate, 'limitations': 'Tone threshold method; calibrate leakage, gain and acoustic propagation. Not a speech intelligibility score.'}


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest='command', required=True)
    make = sub.add_parser('generate'); make.add_argument('output')
    read = sub.add_parser('analyze'); read.add_argument('capture'); read.add_argument('--threshold', type=float, default=.02)
    args = p.parse_args()
    if args.command == 'generate': tone(args.output)
    else: print(json.dumps(analyze(args.capture, args.threshold), indent=2))
