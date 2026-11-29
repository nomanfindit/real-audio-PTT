// SPDX-License-Identifier: Apache-2.0
/// Interval measurements from WebRTC counters. Missing values stay null.
class RtcMetrics {
  final Map<String, Map<String, num>> _previous = {};
  int? _lastMs;
  Map<String, Object?> sample(List<Map<String, Object?>> reports, int nowMs) {
    final dt = _lastMs == null ? null : (nowMs - _lastMs!) / 1000;
    _lastMs = nowMs;
    double? rtt, jitter, bandwidth;
    double sentBytes = 0,
        receivedBytes = 0,
        received = 0,
        lost = 0,
        concealed = 0;
    bool hasSent = false,
        hasReceived = false,
        hasLoss = false,
        hasConcealment = false;
    final seen = <String>{};
    for (final report in reports) {
      final id = report['id'] as String;
      seen.add(id);
      final v = Map<String, Object?>.from(report['values'] as Map);
      final type = report['type'];
      final numbers = <String, num>{
        for (final e in v.entries)
          if (e.value is num) e.key: e.value as num,
      };
      final previous = _previous[id];
      double? delta(String key) {
        final a = numbers[key], b = previous?[key];
        if (a == null || b == null || a < b) return null;
        return (a - b).toDouble();
      }

      _previous[id] = numbers;
      if (type == 'candidate-pair' &&
          v['state'] == 'succeeded' &&
          (v['nominated'] == true || v['selected'] == true)) {
        if (numbers['currentRoundTripTime'] != null) {
          rtt = numbers['currentRoundTripTime']!.toDouble() * 1000;
        }
        bandwidth = numbers['availableOutgoingBitrate']?.toDouble();
      }
      if (type == 'remote-inbound-rtp' &&
          (v['kind'] == 'audio' || v['mediaType'] == 'audio')) {
        if (numbers['roundTripTime'] != null) {
          rtt = numbers['roundTripTime']!.toDouble() * 1000;
        }
      }
      if (type == 'outbound-rtp' &&
          (v['kind'] == 'audio' || v['mediaType'] == 'audio')) {
        final bytes = delta('bytesSent');
        if (bytes != null) {
          sentBytes += bytes;
          hasSent = true;
        }
      }
      if (type == 'inbound-rtp' &&
          (v['kind'] == 'audio' || v['mediaType'] == 'audio')) {
        final bytes = delta('bytesReceived');
        if (bytes != null) {
          receivedBytes += bytes;
          hasReceived = true;
        }
        final p = delta('packetsReceived'), l = delta('packetsLost');
        if (p != null && l != null && p + l > 0) {
          received += p;
          lost += l;
          hasLoss = true;
        }
        if (numbers['jitter'] != null) {
          final j = numbers['jitter']!.toDouble() * 1000;
          if (jitter == null || j > jitter) jitter = j;
        }
        final c = delta('concealedSamples');
        if (c != null) {
          concealed += c;
          hasConcealment = true;
        }
      }
    }
    _previous.removeWhere((id, _) => !seen.contains(id));
    final validDt = dt != null && dt > 0;
    return {
      'elapsedMs': nowMs,
      'rttMs': rtt,
      'jitterMs': jitter,
      'receiveLossPercent': hasLoss ? lost / (received + lost) * 100 : null,
      'sendBitrateBps': validDt && hasSent ? sentBytes * 8 / dt : null,
      'receiveBitrateBps': validDt && hasReceived
          ? receivedBytes * 8 / dt
          : null,
      'availableOutgoingBitrateBps': bandwidth,
      'concealedSamplesDelta': hasConcealment ? concealed : null,
    };
  }
}
