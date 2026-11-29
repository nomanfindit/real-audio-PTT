// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_ptt/rtc/metrics.dart';

void main() {
  Map<String, Object?> report(int packets, int lost, int bytes) => {
    'id': 'a',
    'type': 'inbound-rtp',
    'values': {
      'kind': 'audio',
      'packetsReceived': packets,
      'packetsLost': lost,
      'bytesReceived': bytes,
      'jitter': .012,
    },
  };
  test('derives interval loss and bitrate rather than lifetime ratios', () {
    final m = RtcMetrics();
    expect(m.sample([report(90, 10, 1000)], 0)['receiveLossPercent'], isNull);
    final next = m.sample([report(189, 11, 4000)], 1000);
    expect(next['receiveLossPercent'], 1);
    expect(next['receiveBitrateBps'], 24000);
    expect(next['jitterMs'], 12);
  });
  test(
    'missing, reset or removed counters never become false zero metrics',
    () {
      final m = RtcMetrics();
      m.sample([report(90, 10, 1000)], 0);
      expect(m.sample([report(1, 0, 10)], 1000)['receiveBitrateBps'], isNull);
      expect(m.sample([], 2000)['rttMs'], isNull);
      expect(m.sample([report(2, 0, 20)], 3000)['receiveBitrateBps'], isNull);
    },
  );
}
