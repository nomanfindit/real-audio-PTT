// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'package:amre_core/amre_core.dart';
import 'package:flutter/material.dart';
import 'export.dart';
import 'live_lab.dart';

class LiveView extends StatefulWidget {
  const LiveView({super.key});
  @override
  State<LiveView> createState() => _LiveViewState();
}

class _LiveViewState extends State<LiveView> with WidgetsBindingObserver {
  late final LiveLab lab;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lab = LiveLab();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(lab.release());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    lab.dispose();
    super.dispose();
  }

  String value(String key, String unit, [double divisor = 1]) {
    final v = lab.current[key];
    return v is num
        ? '${(v / divisor).toStringAsFixed(1)} $unit'
        : 'Not available';
  }

  Future<void> save(bool json) async {
    try {
      final name = lab.experimentId.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '_');
      final result = await exportFile(
        '$name.${json ? 'json' : 'csv'}',
        json ? lab.json : lab.csv,
        json ? 'application/json' : 'text/csv',
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result)));
      }
    } catch (e) {
      lab.failure(e);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: lab,
    builder: (context, _) => SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Live audio experiment',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Real microphone → LiveKit SFU → remote speaker. Join from two clients; use headphones. No audio is recorded.',
              ),
              const SizedBox(height: 12),
              Text(
                'Session: ${lab.identity ?? 'not connected'} · ${lab.controller.state.name} · ${lab.room?.remoteParticipants.length ?? 0} remote participants',
              ),
              Text(lab.connectionStatus),
              Text('Interface availability: ${lab.interfaces}'),
              const Text(
                'Mouth-to-ear latency, audible interruptions, energy and physical handover success: not measured.',
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable resilience policy'),
                subtitle: const Text(
                  'Off: standard LiveKit recovery, same PTT floor and measurement harness. Change while disconnected.',
                ),
                value: lab.nrmEnabled,
                onChanged: lab.room != null || lab.busy
                    ? null
                    : (v) {
                        lab.nrmEnabled = v;
                        lab.changed();
                      },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('AMRE proactive forecasting'),
                subtitle: const Text(
                  'Experimental trend forecast and deadline checks; no multipath adapter is installed.',
                ),
                value: lab.proactiveEnabled,
                onChanged: lab.room != null || lab.busy
                    ? null
                    : (v) {
                        lab.proactiveEnabled = v;
                        lab.changed();
                      },
              ),
              DropdownButtonFormField<OperatingMode>(
                initialValue: lab.operatingMode,
                decoration: const InputDecoration(
                  labelText: 'AMRE mode intent (single SFU path available)',
                ),
                items: OperatingMode.values
                    .map((m) => DropdownMenuItem(value: m, child: Text(m.name)))
                    .toList(),
                onChanged: lab.room != null || lab.busy
                    ? null
                    : (m) {
                        if (m != null) {
                          lab.operatingMode = m;
                          lab.changed();
                        }
                      },
              ),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  setting('Active poll (ms)', lab.activePollMs, [
                    100,
                    250,
                    500,
                  ], (v) => lab.activePollMs = v),
                  setting('Idle poll (ms)', lab.idlePollMs, [
                    1000,
                    2000,
                    5000,
                  ], (v) => lab.idlePollMs = v),
                  setting(
                    'Degrade window (ms)',
                    lab.degradeWindowMs,
                    [250, 500, 750, 1500],
                    (v) => lab.degradeWindowMs = v,
                  ),
                  setting(
                    'Recover window (ms)',
                    lab.recoveryWindowMs,
                    [1000, 2000, 5000],
                    (v) => lab.recoveryWindowMs = v,
                  ),
                  setting(
                    'Floor deadline (ms)',
                    lab.floorRequestBudgetMs,
                    [100, 250, 500, 1000],
                    (v) => lab.floorRequestBudgetMs = v,
                  ),
                  setting(
                    'Speech startup (ms)',
                    lab.speechStartupBudgetMs,
                    [500, 1000, 1500, 2000],
                    (v) => lab.speechStartupBudgetMs = v,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'AMRE: ${lab.proactivePlan?.reason ?? 'waiting for real observations'}',
              ),
              if (lab.proactivePlan?.unavailable.isNotEmpty ?? false)
                Text(
                  'Unsupported adapter actions: ${lab.proactivePlan!.unavailable.join(', ')}',
                ),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: lab.busy || lab.connected ? null : lab.connect,
                    child: Text(lab.busy ? 'Connecting…' : 'Join live room'),
                  ),
                  OutlinedButton(
                    onPressed: !lab.wantsConnection
                        ? null
                        : () => lab.disconnect(),
                    child: const Text('Disconnect'),
                  ),
                  OutlinedButton(
                    onPressed: lab.connected ? lab.playback : null,
                    child: const Text('Enable speaker playback'),
                  ),
                  OutlinedButton(
                    onPressed: () => save(true),
                    child: const Text('Export JSON'),
                  ),
                  OutlinedButton(
                    onPressed: () => save(false),
                    child: const Text('Export CSV'),
                  ),
                ],
              ),
              if (lab.error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: SelectableText(
                    lab.error,
                    style: const TextStyle(color: Colors.orangeAccent),
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  metric('RTT TO SFU', value('rttMs', 'ms')),
                  metric(
                    'RECEIVE LOSS / INTERVAL',
                    value('receiveLossPercent', '%'),
                  ),
                  metric('RECEIVE JITTER', value('jitterMs', 'ms')),
                  metric(
                    'RTP SEND BITRATE',
                    value('sendBitrateBps', 'kbps', 1000),
                  ),
                  metric(
                    'RTP RECEIVE BITRATE',
                    value('receiveBitrateBps', 'kbps', 1000),
                  ),
                  metric(
                    'AVAILABLE OUTGOING / EST.',
                    value('availableOutgoingBitrateBps', 'kbps', 1000),
                  ),
                  metric(
                    'CONCEALED SAMPLES / INTERVAL',
                    value('concealedSamplesDelta', 'samples'),
                  ),
                  metric(
                    'LAST SDK RECONNECT',
                    lab.lastRecoveryMs == null
                        ? 'Not measured'
                        : '${lab.lastRecoveryMs} ms',
                  ),
                  metric(
                    'APPLIED ENCODER LIMIT',
                    lab.appliedMaxBitrate == null
                        ? 'Not applied'
                        : '${lab.appliedMaxBitrate! ~/ 1000} kbps',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'RTP counters describe client↔SFU media. Concealment is a diagnostic proxy, not measured audible silence. Missing stats remain unavailable. Data is retained for the latest 10,000 samples/events.',
              ),
              const SizedBox(height: 20),
              Listener(
                onPointerDown: lab.connected
                    ? (_) => unawaited(lab.press())
                    : null,
                onPointerUp: (_) => unawaited(lab.release()),
                onPointerCancel: (_) => unawaited(lab.release()),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: lab.talking ? Colors.teal : Colors.blueGrey.shade800,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    lab.talking
                        ? 'MICROPHONE LIVE · release to stop'
                        : lab.held
                        ? 'Requesting floor…'
                        : 'HOLD TO TALK · server lease, maximum 5 seconds',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Polling: ${lab.activePollMs} ms with active audio; ${lab.idlePollMs} ms idle. Degradation window ${lab.degradeWindowMs} ms; recovery window ${lab.recoveryWindowMs} ms. Research settings, not validated targets.',
              ),
              const SizedBox(height: 16),
              const Text('Experiment timeline', style: TextStyle(fontSize: 20)),
              ...lab.events.reversed
                  .take(20)
                  .map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: SelectableText(
                        '${e['elapsedMs']} ms  ${e['type']}  ${Map.of(e)
                          ..remove('utc')
                          ..remove('elapsedMs')
                          ..remove('type')}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget setting(
    String label,
    int value,
    List<int> values,
    void Function(int) update,
  ) => SizedBox(
    width: 220,
    child: DropdownButtonFormField<int>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: values
          .map((v) => DropdownMenuItem(value: v, child: Text('$v')))
          .toList(),
      onChanged: lab.room != null || lab.busy
          ? null
          : (v) {
              if (v != null) {
                update(v);
                lab.changed();
              }
            },
    ),
  );
  Widget metric(String name, String v) => Container(
    width: 240,
    padding: const EdgeInsets.all(16),
    color: const Color(0xff1c2530),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: const TextStyle(fontSize: 10, color: Colors.white60)),
        const SizedBox(height: 10),
        Text(v, style: const TextStyle(fontSize: 18)),
      ],
    ),
  );
}
