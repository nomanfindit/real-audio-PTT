// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'package:flutter/material.dart' hide Route;
import 'package:nrm_core/nrm_core.dart';
import 'rtc/live_view.dart';

void main() => runApp(const Call10App());

class Call10App extends StatelessWidget {
  const Call10App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      colorSchemeSeed: const Color(0xff72e6b3),
      scaffoldBackgroundColor: const Color(0xff10151c),
      useMaterial3: true,
    ),
    home: const LabHome(),
  );
}

class LabHome extends StatelessWidget {
  const LabHome({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Call10 RTC research lab'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Live RTC'),
            Tab(text: 'Synthetic policy'),
          ],
        ),
      ),
      body: const TabBarView(children: [LiveView(), Lab()]),
    ),
  );
}

class Lab extends StatefulWidget {
  const Lab({super.key});
  @override
  State<Lab> createState() => _LabState();
}

class _LabState extends State<Lab> {
  NrmController controller = NrmController();
  final floor = LocalFloor();
  final clock = Stopwatch()..start();
  FloorGrant? grant;
  Timer? timer;
  String scenario = 'Healthy';
  bool talking = false;
  double rtt = 55, loss = 0, jitter = 5;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        controller.observe(
          Observation(
            rttMs: rtt,
            lossPercent: loss,
            jitterMs: jitter,
            reachable: scenario != 'Outage',
          ),
        );
        if (grant != null && !floor.valid(grant!, clock.elapsed)) release();
        if (!controller.transmitReady) talking = false;
      });
    });
  }

  void release() {
    if (grant != null) floor.release(grant!);
    grant = null;
    talking = false;
    controller.revokeFloor();
  }

  void connect() {
    release();
    if (controller.state == NrmState.stopped) controller = NrmController();
    final generation = controller.connect();
    readyLater(generation);
  }

  void readyLater(int generation) {
    // Synthetic authenticated readiness; no transport or authentication yet.
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted || scenario == 'Outage') return;
      setState(() => controller.ready(generation, authenticated: true));
    });
  }

  void press() {
    if (scenario == 'Outage' ||
        ![NrmState.healthy, NrmState.degraded].contains(controller.state)) {
      return;
    }
    grant = floor.acquire('local-operator', clock.elapsed);
    if (grant != null) controller.authorizeFloor(grant!.epoch);
    talking = controller.transmitReady;
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.stop();
    clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('CALL10  /  Resilience lab'),
      actions: const [
        Padding(padding: EdgeInsets.all(16), child: Text('LOCAL PROTOTYPE')),
      ],
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Keep the conversation moving.',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Synthetic network observations · Simulated media readiness · No microphone or live audio',
              ),
              const SizedBox(height: 28),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  metric('CONTROLLER', controller.state.name.toUpperCase()),
                  metric('ACTIVE PATH', controller.route.name),
                  metric('RTT', '$rtt ms'),
                  metric('PACKET LOSS', '$loss%'),
                  metric(
                    'REQUESTED AUDIO',
                    '${controller.suggestedBitrateKbps} kbps',
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Network controls',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton(
                            onPressed: () => setState(connect),
                            child: const Text('Connect / recover'),
                          ),
                          OutlinedButton(
                            onPressed: () => setState(() {
                              release();
                              readyLater(
                                controller.changeNetwork(
                                  controller.route == Route.wifi
                                      ? Route.cellular
                                      : Route.wifi,
                                ),
                              );
                            }),
                            child: const Text('Switch Wi-Fi / cellular'),
                          ),
                          OutlinedButton(
                            onPressed: () => setState(() {
                              release();
                              controller.stop();
                            }),
                            child: const Text('Stop'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 10,
                        children: ['Healthy', 'Congested', 'Outage']
                            .map(
                              (value) => ChoiceChip(
                                label: Text(value),
                                selected: scenario == value,
                                onSelected: (_) => setState(() {
                                  scenario = value;
                                  rtt = value == 'Congested' ? 240 : 55;
                                  loss = value == 'Outage'
                                      ? 100
                                      : value == 'Congested'
                                      ? 8
                                      : 0;
                                  jitter = value == 'Congested' ? 60 : 5;
                                  if (value == 'Outage') {
                                    release();
                                    controller.observe(
                                      Observation(
                                        rttMs: rtt,
                                        lossPercent: loss,
                                        jitterMs: jitter,
                                        reachable: false,
                                      ),
                                    );
                                  } else if (controller.state ==
                                      NrmState.offline) {
                                    connect();
                                  }
                                }),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Policy: degrade after 3 poor samples; recover after 5 stable samples. One sample per second.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Operations channel',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              talking
                                  ? 'Simulated transmit gate open · epoch ${grant?.epoch}'
                                  : 'Floor released · hold to request a 5-second lease',
                            ),
                            const Text(
                              'Local floor model only; no backend authorization.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Listener(
                        onPointerDown: (_) => setState(press),
                        onPointerUp: (_) => setState(release),
                        onPointerCancel: (_) => setState(release),
                        child: Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: talking
                                ? Colors.teal
                                : Colors.blueGrey.shade800,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Column(
                            children: [
                              Icon(Icons.mic, size: 30),
                              Text('HOLD TO TALK'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Controller events',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (controller.events.isEmpty)
                const Text('Connect to start a local experiment.'),
              ...controller.events
                  .take(12)
                  .map(
                    (event) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Text(
                        event,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget metric(String label, String value) => Container(
    width: 195,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xff1c2530),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.white60),
        ),
        const SizedBox(height: 12),
        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
