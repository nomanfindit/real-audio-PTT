// SPDX-License-Identifier: Apache-2.0
import 'package:nrm_core/nrm_core.dart';
import 'package:test/test.dart';

void main() {
  const bad = Observation(
    rttMs: 200,
    lossPercent: 5,
    jitterMs: 20,
    reachable: true,
  );
  const good = Observation(
    rttMs: 60,
    lossPercent: 0,
    jitterMs: 5,
    reachable: true,
  );
  test('elapsed windows are independent of polling frequency', () {
    final c = NrmController();
    c.ready(c.connect(), authenticated: true);
    c.observe(bad, elapsed: Duration.zero);
    c.observe(bad, elapsed: const Duration(milliseconds: 500));
    expect(c.state, NrmState.healthy);
    c.observe(bad, elapsed: const Duration(milliseconds: 750));
    expect(c.state, NrmState.degraded);
    c.observe(good, elapsed: const Duration(seconds: 1));
    c.observe(good, elapsed: const Duration(milliseconds: 2900));
    expect(c.state, NrmState.degraded);
    c.observe(good, elapsed: const Duration(seconds: 3));
    expect(c.state, NrmState.healthy);
  });
}
