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
    jitterMs: 4,
    reachable: true,
  );
  test('hysteresis requires three bad and five good samples', () {
    final c = NrmController();
    c.ready(c.connect(), authenticated: true);
    c.observe(bad);
    c.observe(bad);
    expect(c.state, NrmState.healthy);
    c.observe(bad);
    expect(c.state, NrmState.degraded);
    for (var i = 0; i < 4; i++) {
      c.observe(good);
    }
    expect(c.state, NrmState.degraded);
    c.observe(good);
    expect(c.state, NrmState.healthy);
  });
  test('handover rejects stale readiness and requires fresh floor', () {
    final c = NrmController();
    final old = c.connect();
    c.ready(old, authenticated: true);
    c.authorizeFloor(1);
    expect(c.transmitReady, isTrue);
    final next = c.changeNetwork(Route.cellular);
    c.ready(old, authenticated: true);
    expect(c.transmitReady, isFalse);
    c.ready(next, authenticated: false);
    expect(c.state, NrmState.handover);
    c.ready(next, authenticated: true);
    expect(c.transmitReady, isFalse);
    c.authorizeFloor(2);
    expect(c.transmitReady, isTrue);
  });
  test('outage and stop fence late events', () {
    final c = NrmController();
    final g = c.connect();
    c.ready(g, authenticated: true);
    c.authorizeFloor(1);
    c.observe(
      const Observation(
        rttMs: 0,
        lossPercent: 100,
        jitterMs: 0,
        reachable: false,
      ),
    );
    c.ready(g, authenticated: true);
    expect(c.state, NrmState.offline);
    expect(c.transmitReady, isFalse);
    c.stop();
    c.ready(c.generation, authenticated: true);
    expect(c.state, NrmState.stopped);
  });
  test('floor grants exclude contenders and fence expired leases', () {
    final floor = LocalFloor();
    final a = floor.acquire('a', Duration.zero)!;
    expect(floor.acquire('b', Duration.zero), isNull);
    expect(floor.acquire('a', Duration.zero), same(a));
    final b = floor.acquire('b', const Duration(seconds: 5))!;
    floor.release(a);
    expect(floor.valid(b, const Duration(seconds: 6)), isTrue);
    expect(b.epoch, greaterThan(a.epoch));
    expect(floor.valid(a, const Duration(seconds: 6)), isFalse);
  });
  test('full jitter uses capped exponential delays', () {
    expect(NrmController.retryDelay(0, .5).inMilliseconds, 250);
    expect(NrmController.retryDelay(100, .5).inMilliseconds, 15000);
  });
}
