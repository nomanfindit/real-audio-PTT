// SPDX-License-Identifier: Apache-2.0
/// Local experimental policy. Thresholds are hypotheses, not validated defaults.
library;

enum NrmState {
  idle,
  connecting,
  healthy,
  degraded,
  handover,
  recovering,
  offline,
  stopped,
}

enum Route { wifi, cellular }

class Observation {
  const Observation({
    required this.rttMs,
    required this.lossPercent,
    required this.jitterMs,
    required this.reachable,
  });
  final double rttMs, lossPercent, jitterMs;
  final bool reachable;
}

class FloorGrant {
  const FloorGrant(this.holder, this.epoch, this.expiresAt);
  final String holder;
  final int epoch;
  final Duration expiresAt;
}

/// Single-process prototype; callers supply monotonic elapsed time.
/// Production authorization and persistence belong in an authenticated backend.
class LocalFloor {
  int _epoch = 0;
  FloorGrant? _grant;
  FloorGrant? acquire(String holder, Duration now) {
    final current = _grant;
    if (current != null && now < current.expiresAt) {
      return current.holder == holder ? current : null;
    }
    return _grant = FloorGrant(
      holder,
      ++_epoch,
      now + const Duration(seconds: 5),
    );
  }

  bool valid(FloorGrant grant, Duration now) =>
      identical(grant, _grant) && now < grant.expiresAt;
  void release(FloorGrant grant) {
    if (identical(grant, _grant)) _grant = null;
  }
}

class NrmController {
  NrmState state = NrmState.idle;
  Route route = Route.wifi;
  int generation = 0;
  int _bad = 0, _good = 0;
  Duration? _badSince, _goodSince;
  final Duration degradeWindow, recoveryWindow;
  NrmController({
    this.degradeWindow = const Duration(milliseconds: 750),
    this.recoveryWindow = const Duration(seconds: 2),
  });
  bool _mediaReady = false;
  int? _floorEpoch;
  final List<String> events = [];
  bool get transmitReady =>
      _mediaReady &&
      _floorEpoch != null &&
      (state == NrmState.healthy || state == NrmState.degraded);
  int get suggestedBitrateKbps => state == NrmState.degraded ? 12 : 24;
  void _set(NrmState next, String reason) {
    state = next;
    events.insert(0, '${next.name}: $reason');
    if (events.length > 80) events.removeLast();
  }

  void _closeGate() {
    _mediaReady = false;
    _floorEpoch = null;
  }

  int connect() {
    if (state == NrmState.stopped) return generation;
    generation++;
    _bad = _good = 0;
    _badSince = _goodSince = null;
    _closeGate();
    _set(NrmState.connecting, 'Preparing route');
    return generation;
  }

  void observe(Observation sample, {Duration? elapsed}) {
    if (state == NrmState.stopped || state == NrmState.idle) return;
    if (!sample.reachable) {
      generation++;
      _closeGate();
      _bad = _good = 0;
      _badSince = _goodSince = null;
      _set(NrmState.offline, 'No validated route; transmit gate closed');
      return;
    }
    if (state != NrmState.healthy && state != NrmState.degraded) return;
    _bad = sample.rttMs > 150 || sample.lossPercent > 3 ? _bad + 1 : 0;
    _good = sample.rttMs < 100 && sample.lossPercent < 1 ? _good + 1 : 0;
    final bad = sample.rttMs > 150 || sample.lossPercent > 3;
    final good = sample.rttMs < 100 && sample.lossPercent < 1;
    _badSince = bad ? (_badSince ?? elapsed) : null;
    _goodSince = good ? (_goodSince ?? elapsed) : null;
    final degraded = elapsed == null
        ? _bad >= 3
        : _badSince != null && elapsed - _badSince! >= degradeWindow;
    final recovered = elapsed == null
        ? _good >= 5
        : _goodSince != null && elapsed - _goodSince! >= recoveryWindow;
    if (degraded && state == NrmState.healthy)
      _set(NrmState.degraded, 'Sustained degradation; request 12 kbps');
    if (recovered && state == NrmState.degraded)
      _set(NrmState.healthy, 'Stable quality; request 24 kbps');
  }

  int changeNetwork(Route next) {
    if (state == NrmState.stopped || state == NrmState.idle) return generation;
    route = next;
    generation++;
    _bad = _good = 0;
    _badSince = _goodSince = null;
    _closeGate();
    _bad = _good = 0;
    _badSince = _goodSince = null;
    _set(
      NrmState.handover,
      'Validate ${next.name}; require fresh floor authorization',
    );
    return generation;
  }

  void ready(int eventGeneration, {required bool authenticated}) {
    if (eventGeneration != generation ||
        state == NrmState.stopped ||
        !authenticated)
      return;
    if (![
      NrmState.connecting,
      NrmState.handover,
      NrmState.recovering,
    ].contains(state))
      return;
    _mediaReady = true;
    _set(NrmState.healthy, 'Authenticated route ready');
  }

  void authorizeFloor(int epoch) {
    if (_mediaReady) _floorEpoch = epoch;
  }

  void revokeFloor() {
    _floorEpoch = null;
  }

  void timeout(int eventGeneration) {
    if (eventGeneration != generation || state == NrmState.stopped) return;
    _closeGate();
    _set(NrmState.recovering, 'Route deadline exceeded');
  }

  void stop() {
    generation++;
    _bad = _good = 0;
    _badSince = _goodSince = null;
    _closeGate();
    _set(NrmState.stopped, 'Resources released');
  }

  /// Inject a uniform [0, 1) random value for reproducible full-jitter tests.
  static Duration retryDelay(int attempt, double random) {
    if (attempt < 0 || random < 0 || random >= 1)
      throw ArgumentError('Invalid retry inputs');
    final capMs = attempt >= 6 ? 30000 : 500 * (1 << attempt);
    return Duration(milliseconds: (capMs * random).floor());
  }
}
