// SPDX-License-Identifier: Apache-2.0
/// Experimental orchestration policy. No media protocol or Call10 dependency.
library;

enum OperatingMode { eco, performance, critical }

enum AmreAction { observe, protectAudio, recoverNow, expire }

class Deadline {
  const Deadline({required this.createdAt, required this.budget});
  final Duration createdAt, budget;
  Duration get expiresAt => createdAt + budget;
  bool expired(Duration now) => now >= expiresAt;
  Duration remaining(Duration now) =>
      expired(now) ? Duration.zero : expiresAt - now;

  /// Use measured path estimates supplied by the adapter, not RTT/2 guesses.
  bool canArrive(
    Duration now,
    Duration predictedTransit,
    Duration safetyMargin,
  ) =>
      predictedTransit >= Duration.zero &&
      safetyMargin >= Duration.zero &&
      now + predictedTransit + safetyMargin < expiresAt;
}

class Capabilities {
  const Capabilities({
    this.warmStandby = false,
    this.packetDuplication = false,
    this.deadlinePacketDrop = false,
    this.localOfflineP2p = false,
  });
  final bool warmStandby,
      packetDuplication,
      deadlinePacketDrop,
      localOfflineP2p;
}

class NetworkPoint {
  const NetworkPoint({required this.at, this.rttMs, this.lossPercent});
  final Duration at;
  final double? rttMs, lossPercent;
}

class AmrePlan {
  const AmrePlan({
    required this.action,
    required this.reason,
    required this.latestCompletion,
    this.predictedRttMs,
    this.predictedLossPercent,
    this.confidence = 0,
    this.prepareStandby = false,
    this.duplicateCriticalPackets = false,
    this.unavailable = const [],
  });
  final AmreAction action;
  final String reason;
  final Duration latestCompletion;
  final double? predictedRttMs, predictedLossPercent;

  /// Heuristic fit/support score, not calibrated failure probability.
  final double confidence;
  final bool prepareStandby, duplicateCriticalPackets;
  final List<String> unavailable;
}

class AmrePolicy {
  AmrePolicy({
    this.mode = OperatingMode.performance,
    this.capabilities = const Capabilities(),
    this.horizon = const Duration(milliseconds: 750),
    this.rttBudgetMs = 150,
    this.lossBudgetPercent = 3,
    this.dwell = const Duration(milliseconds: 250),
  });
  final OperatingMode mode;
  final Capabilities capabilities;
  final Duration horizon, dwell;
  final double rttBudgetMs, lossBudgetPercent;
  final List<NetworkPoint> _points = [];
  Duration? _riskSince;
  void add(NetworkPoint point) {
    if (_points.isNotEmpty && point.at <= _points.last.at) return;
    final rtt = point.rttMs, loss = point.lossPercent;
    if ((rtt != null && (!rtt.isFinite || rtt < 0)) ||
        (loss != null && (!loss.isFinite || loss < 0 || loss > 100)))
      return;
    _points.add(point);
    _points.removeWhere((p) => point.at - p.at > const Duration(seconds: 4));
    if (_points.length > 100) _points.removeAt(0);
  }

  ({double prediction, double confidence})? _forecast(
    double? Function(NetworkPoint) metric,
    Duration now,
    Duration ahead,
  ) {
    final points = _points
        .where(
          (p) =>
              metric(p) != null &&
              p.at <= now &&
              now - p.at <= const Duration(seconds: 4),
        )
        .toList();
    if (points.length < 4 ||
        points.last.at - points.first.at < const Duration(milliseconds: 500) ||
        now - points.last.at > const Duration(seconds: 1))
      return null;
    final xs = points
        .map((p) => (p.at - points.first.at).inMicroseconds / 1000000)
        .toList();
    final ys = points.map((p) => metric(p)!).toList();
    final mx = xs.reduce((a, b) => a + b) / xs.length;
    final my = ys.reduce((a, b) => a + b) / ys.length;
    double variance = 0, covariance = 0;
    for (var i = 0; i < xs.length; i++) {
      variance += (xs[i] - mx) * (xs[i] - mx);
      covariance += (xs[i] - mx) * (ys[i] - my);
    }
    if (variance == 0) return null;
    final slope = covariance / variance;
    final target = (now + ahead - points.first.at).inMicroseconds / 1000000;
    double residual = 0;
    for (var i = 0; i < xs.length; i++) {
      final d = ys[i] - (my + slope * (xs[i] - mx));
      residual += d * d;
    }
    final mse = residual / xs.length;
    final confidence =
        (1 / (1 + mse / (my * my + 1)) * (xs.length / 8).clamp(0, 1))
            .clamp(0, 1)
            .toDouble();
    return (
      prediction: (my + slope * (target - mx))
          .clamp(0, double.infinity)
          .toDouble(),
      confidence: confidence,
    );
  }

  AmrePlan evaluate({
    required Duration now,
    required Deadline deadline,
    bool hardFailure = false,
  }) {
    final remaining = deadline.remaining(now);
    final ahead = remaining < horizon ? remaining : horizon;
    if (deadline.expired(now)) {
      _riskSince = null;
      return AmrePlan(
        action: AmreAction.expire,
        reason: 'Communication deadline exhausted; discard stale work',
        latestCompletion: deadline.expiresAt,
      );
    }
    if (hardFailure)
      return AmrePlan(
        action: AmreAction.recoverNow,
        reason: 'Hard transport failure; recover within remaining budget',
        latestCompletion: deadline.expiresAt,
      );
    final rtt = _forecast((p) => p.rttMs, now, ahead);
    final loss = _forecast((p) => p.lossPercent, now, ahead);
    final rttRisk =
        rtt != null && rtt.confidence >= .5 && rtt.prediction > rttBudgetMs;
    final lossRisk =
        loss != null &&
        loss.confidence >= .5 &&
        loss.prediction > lossBudgetPercent;
    final risk = rttRisk || lossRisk;
    _riskSince = risk ? (_riskSince ?? now) : null;
    final act = risk && now - _riskSince! >= dwell;
    final standbyIntent = act && mode != OperatingMode.eco;
    final duplicateIntent = act && mode == OperatingMode.critical;
    return AmrePlan(
      action: act ? AmreAction.protectAudio : AmreAction.observe,
      reason: act
          ? 'Forecast exceeds transport budget within ${ahead.inMilliseconds} ms'
          : risk
          ? 'Forecast risk awaiting dwell'
          : rtt == null && loss == null
          ? 'Insufficient fresh observations'
          : 'Forecast within transport budget',
      latestCompletion: now + ahead,
      predictedRttMs: rtt?.prediction,
      predictedLossPercent: loss?.prediction.clamp(0, 100).toDouble(),
      confidence: rttRisk
          ? rtt.confidence
          : lossRisk
          ? loss.confidence
          : rtt?.confidence ?? loss?.confidence ?? 0,
      prepareStandby: standbyIntent && capabilities.warmStandby,
      duplicateCriticalPackets:
          duplicateIntent && capabilities.packetDuplication,
      unavailable: [
        if (standbyIntent && !capabilities.warmStandby) 'warm standby',
        if (duplicateIntent && !capabilities.packetDuplication)
          'packet duplication',
      ],
    );
  }
}

/// Input costs must be normalized against measured baselines. Authorization,
/// media readiness and deadline feasibility are mandatory eligibility gates.
class RouteCandidate {
  const RouteCandidate({
    required this.id,
    required this.authorized,
    required this.ready,
    required this.generation,
    required this.predictedTransit,
    required this.latencyCost,
    required this.gapCost,
    required this.energyCost,
    required this.bandwidthCost,
  });
  final String id;
  final bool authorized, ready;
  final int generation;
  final Duration predictedTransit;
  final double latencyCost, gapCost, energyCost, bandwidthCost;
}

RouteCandidate? selectRoute({
  required List<RouteCandidate> routes,
  required int generation,
  required Duration now,
  required Deadline deadline,
  required OperatingMode mode,
  String? currentRoute,
  double switchingPenalty = .15,
}) {
  final eligible = routes
      .where(
        (r) =>
            r.authorized &&
            r.ready &&
            r.generation == generation &&
            deadline.canArrive(
              now,
              r.predictedTransit,
              const Duration(milliseconds: 20),
            ) &&
            [
              r.latencyCost,
              r.gapCost,
              r.energyCost,
              r.bandwidthCost,
            ].every((v) => v.isFinite && v >= 0),
      )
      .toList();
  double score(RouteCandidate r) =>
      r.latencyCost +
      r.gapCost * (mode == OperatingMode.critical ? 3 : 2) +
      r.energyCost * (mode == OperatingMode.eco ? 2 : .5) +
      r.bandwidthCost * (mode == OperatingMode.eco ? 2 : .5) +
      (r.id == currentRoute ? 0 : switchingPenalty);
  eligible.sort((a, b) => score(a).compareTo(score(b)));
  return eligible.isEmpty ? null : eligible.first;
}
