# SPDX-License-Identifier: Apache-2.0
import array
import math
from pathlib import Path
import tempfile
import unittest
import wave
from probe import analyze

class ProbeTest(unittest.TestCase):
    def test_known_delay_and_gap(self):
        rate = 48000
        def sample(i):
            return int(6000 * math.sin(2 * math.pi * 997 * i / rate)) if rate // 2 <= i < rate * 2 else 0
        frames = array.array('h')
        for i in range(rate * 3):
            received = sample(i - 6720)  # 140 ms known delay
            if rate <= i < rate + 1920: received = 0  # 40 ms known interruption
            frames.extend((sample(i), received))
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / 'synthetic.wav'
            with wave.open(str(path), 'wb') as w:
                w.setparams((2, 2, rate, 0, 'NONE', 'not compressed')); w.writeframes(frames.tobytes())
            result = analyze(path)
        self.assertEqual(result['onsetLatencyMs'], 140)
        self.assertEqual(result['toneInterruptionTotalMs'], 40)

if __name__ == '__main__': unittest.main()
