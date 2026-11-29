// SPDX-License-Identifier: Apache-2.0
import 'package:amre_core/amre_core.dart';
import 'package:test/test.dart';

void main() {
  const deadline = Deadline(
    createdAt: Duration.zero,
    budget: Duration(seconds: 3),
  );
  AmrePlan trend(AmrePolicy policy) {
    late AmrePlan plan;
    for (var i = 0; i < 6; i++) {
      final now = Duration(milliseconds: i * 250);
      policy.add(NetworkPoint(at: now, rttMs: 60 + i * 15.0, lossPercent: 0));
      plan = policy.evaluate(now: now, deadline: deadline);
    }
    return plan;
  }

  test('forecast acts before current RTT crosses threshold', () {
    final plan = trend(AmrePolicy());
    expect(plan.action, AmreAction.protectAudio);
    expect(plan.predictedRttMs, greaterThan(150));
    expect(plan.latestCompletion, lessThanOrEqualTo(deadline.expiresAt));
  });
  test('critical intent never invents unsupported transport capabilities', () {
    final plan = trend(AmrePolicy(mode: OperatingMode.critical));
    expect(plan.prepareStandby, isFalse);
    expect(plan.duplicateCriticalPackets, isFalse);
    expect(
      plan.unavailable,
      containsAll(['warm standby', 'packet duplication']),
    );
  });
  test('eco never requests extra paths even when supported', () {
    final plan = trend(
      AmrePolicy(
        mode: OperatingMode.eco,
        capabilities: const Capabilities(
          warmStandby: true,
          packetDuplication: true,
        ),
      ),
    );
    expect(plan.prepareStandby, isFalse);
    expect(plan.duplicateCriticalPackets, isFalse);
  });
  test('expired work cannot recover or extend its deadline', () {
    final plan = AmrePolicy().evaluate(
      now: const Duration(seconds: 3),
      deadline: deadline,
      hardFailure: true,
    );
    expect(plan.action, AmreAction.expire);
    expect(plan.latestCompletion, deadline.expiresAt);
    expect(
      deadline.canArrive(
        const Duration(seconds: 2),
        const Duration(seconds: 1),
        Duration.zero,
      ),
      isFalse,
    );
  });
  test('missing and stale observations do not invent risk', () {
    final policy = AmrePolicy();
    expect(
      policy.evaluate(now: Duration.zero, deadline: deadline).action,
      AmreAction.observe,
    );
    trend(policy);
    expect(
      policy
          .evaluate(now: const Duration(milliseconds: 2500), deadline: deadline)
          .action,
      AmreAction.observe,
    );
  });
  test('hard failure bypasses prediction dwell', () {
    expect(
      AmrePolicy()
          .evaluate(
            now: const Duration(milliseconds: 1),
            deadline: deadline,
            hardFailure: true,
          )
          .action,
      AmreAction.recoverNow,
    );
  });
  test(
    'route selection excludes stale, unauthorized, unready and late paths',
    () {
      RouteCandidate route(
        String id, {
        bool authorized = true,
        bool ready = true,
        int generation = 1,
        int transitMs = 20,
      }) => RouteCandidate(
        id: id,
        authorized: authorized,
        ready: ready,
        generation: generation,
        predictedTransit: Duration(milliseconds: transitMs),
        latencyCost: .2,
        gapCost: .2,
        energyCost: .2,
        bandwidthCost: .2,
      );
      final winner = selectRoute(
        routes: [
          route('stale', generation: 0),
          route('unauthorized', authorized: false),
          route('unready', ready: false),
          route('late', transitMs: 4000),
          route('valid'),
        ],
        generation: 1,
        now: Duration.zero,
        deadline: deadline,
        mode: OperatingMode.performance,
      );
      expect(winner?.id, 'valid');
    },
  );
}
