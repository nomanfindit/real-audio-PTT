// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:amre_core/amre_core.dart';
import 'package:amre_core/audio_budget.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart';
import 'package:nrm_core/nrm_core.dart';
import 'metrics.dart';

class LiveLab extends ChangeNotifier {
  LiveLab({String? endpoint})
    : endpoint =
          endpoint ??
          (kIsWeb
              ? Uri.base.origin
              : const String.fromEnvironment(
                  'LAB_URL',
                  defaultValue: 'http://10.0.2.2:8080',
                ));
  final String endpoint;
  final clock = Stopwatch()..start();
  String experimentId = 'trial-${DateTime.now().toUtc().toIso8601String()}';
  final List<Map<String, Object?>> events = [], samples = [];
  final http.Client client = http.Client();
  RtcMetrics metrics = RtcMetrics();
  AudioBudget audioBudget = AudioBudget();
  NrmController controller = NrmController();
  Room? room;
  EventsListener<RoomEvent>? listener;
  StreamSubscription<List<ConnectivityResult>>? network;
  Timer? monitor, lease, retryTimer, stableTimer;
  bool _wantConnection = false;
  int _retryAttempt = 0;
  final Random _random = Random();
  String connectionStatus = 'Not connected';

  void queueRetry() {
    if (!_wantConnection || _disposed || retryTimer != null) return;
    final delay = NrmController.retryDelay(
      _retryAttempt++,
      _random.nextDouble(),
    );
    connectionStatus =
        'Waiting for a reachable media path · retrying automatically';
    event('retry_scheduled', {
      'attempt': _retryAttempt,
      'delayMs': delay.inMilliseconds,
    });
    retryTimer = Timer(delay, () {
      retryTimer = null;
      if (_wantConnection && !_disposed) {
        if (busy) {
          queueRetry();
        } else {
          unawaited(connect(retry: true));
        }
      }
    });
  }

  Future<void> terminalRecovery() async {
    if (busy || !_wantConnection || _disposed) return;
    busy = true;
    try {
      await disconnect(invalidate: false);
    } finally {
      busy = false;
      queueRetry();
      changed();
    }
  }

  Future<void> watchNetwork() async {
    if (network != null) return;
    try {
      interfaces = (await Connectivity().checkConnectivity())
          .map((e) => e.name)
          .join(', ');
      if (_disposed || !_wantConnection) return;
      network = Connectivity().onConnectivityChanged.listen((value) {
        interfaces = value.map((e) => e.name).join(', ');
        event('interface_event', {'interfaces': interfaces});
        // Interface availability is a hint, not media or internet reachability.
        if (_wantConnection && !busy && !connected && room == null) {
          retryTimer?.cancel();
          retryTimer = null;
          unawaited(connect(retry: true));
        }
      });
    } catch (e) {
      event('interface_monitor_unavailable', {'message': e.toString()});
    }
  }

  LocalAudioTrack? localTrack;
  String? localSid, bearer, identity, serverVersion;
  int? floorEpoch;
  int _operation = 0, _ptt = 0, _pollGeneration = 0;
  int? _recoveryStart;
  bool busy = false,
      talking = false,
      held = false,
      _sampling = false,
      _disposed = false,
      _pressPending = false;
  bool nrmEnabled = true, proactiveEnabled = true;
  OperatingMode operatingMode = OperatingMode.performance;
  AmrePolicy amre = AmrePolicy();
  AmrePlan? proactivePlan;
  int floorRequestBudgetMs = 250, speechStartupBudgetMs = 1500;
  String? _lastProactiveEvent;
  int activePollMs = 250, idlePollMs = 1000;
  int degradeWindowMs = 750, recoveryWindowMs = 2000;
  String interfaces = 'Unknown (browser interface visibility is limited)',
      error = '';
  int? appliedMaxBitrate, lastRecoveryMs;
  Map<String, Object?> current = {};
  bool get wantsConnection => _wantConnection;
  bool get connected => room?.connectionState == ConnectionState.connected;
  void changed() {
    if (!_disposed) notifyListeners();
  }

  void event(String type, [Map<String, Object?> data = const {}]) {
    events.add({
      'elapsedMs': clock.elapsedMilliseconds,
      'utc': DateTime.now().toUtc().toIso8601String(),
      'type': type,
      ...data,
    });
    if (events.length > 10000) events.removeAt(0);
    changed();
  }

  void failure(Object e) {
    error = e.toString();
    event('error', {'message': error});
  }

  Future<Map<String, dynamic>> api(
    String path,
    Map<String, Object?> data,
  ) async {
    final response = await client
        .post(
          Uri.parse('$endpoint/api/$path'),
          headers: {
            'Content-Type': 'application/json',
            if (bearer != null) 'Authorization': 'Bearer $bearer',
          },
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 8));
    final result = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw StateError(
        result['error']?.toString() ?? 'HTTP ${response.statusCode}',
      );
    }
    return result;
  }

  Future<void> connect({bool retry = false}) async {
    if (busy || _disposed) return;
    _wantConnection = true;
    retryTimer?.cancel();
    retryTimer = null;
    busy = true;
    error = '';
    connectionStatus = retry ? 'Revalidating media path…' : 'Connecting…';
    changed();
    final op = ++_operation;
    try {
      await disconnect(invalidate: false);
      await watchNetwork();
      if (_disposed || op != _operation || !_wantConnection) return;
      controller = NrmController(
        degradeWindow: Duration(milliseconds: degradeWindowMs),
        recoveryWindow: Duration(milliseconds: recoveryWindowMs),
      );
      metrics = RtcMetrics();
      audioBudget = AudioBudget();
      amre = AmrePolicy(mode: operatingMode);
      proactivePlan = null;
      _lastProactiveEvent = null;
      if (!retry) {
        clock.reset();
        events.clear();
        samples.clear();
      }
      current = {};
      if (!retry) {
        experimentId = 'trial-${DateTime.now().toUtc().toIso8601String()}';
      }
      lastRecoveryMs = null;
      _recoveryStart = null;
      final generation = controller.connect();
      final session = await api('session', {});
      if (_disposed || op != _operation) return;
      bearer = session['bearer'] as String;
      identity = session['identity'] as String;
      final next = Room(
        roomOptions: const RoomOptions(
          defaultAudioPublishOptions: AudioPublishOptions(
            encoding: AudioEncoding(maxBitrate: 24000),
            dtx: false,
            red: false,
          ),
        ),
      );
      room = next;
      listener = next.createListener()
        ..on<RoomReconnectingEvent>((_) => recovering('sdk_full_reconnect'))
        ..on<RoomResumingEvent>((_) => recovering('sdk_signaling_resume'))
        ..on<RoomReconnectedEvent>((_) {
          if (_recoveryStart != null) {
            lastRecoveryMs = clock.elapsedMilliseconds - _recoveryStart!;
          }
          _recoveryStart = null;
          controller.ready(controller.generation, authenticated: true);
          connectionStatus = 'Connected';
          event('sdk_reconnected', {'signalingRecoveryMs': lastRecoveryMs});
        })
        ..on<RoomDisconnectedEvent>((e) {
          unawaited(release());
          controller.observe(
            const Observation(
              rttMs: 0,
              lossPercent: 0,
              jitterMs: 0,
              reachable: false,
            ),
          );
          connectionStatus = 'Media path unavailable';
          event('sdk_disconnected', {'reason': e.reason?.name});
          // Administrative removal must not be bypassed by auto-enrollment.
          if ([
            DisconnectReason.participantRemoved,
            DisconnectReason.roomDeleted,
            DisconnectReason.duplicateIdentity,
            DisconnectReason.clientInitiated,
          ].contains(e.reason)) {
            _wantConnection = false;
            retryTimer?.cancel();
            retryTimer = null;
            connectionStatus = 'Session ended · join explicitly to start again';
          } else {
            unawaited(terminalRecovery());
          }
        })
        ..on<ParticipantConnectedEvent>((_) => event('participant_connected'))
        ..on<TrackSubscribedEvent>((_) {
          event('track_subscribed');
          schedule(immediate: true);
        })
        ..on<TrackUnmutedEvent>((_) => schedule(immediate: true));
      await next.connect(session['url'] as String, session['token'] as String);
      if (_disposed || op != _operation) {
        await next.disconnect();
        return;
      }
      controller.ready(generation, authenticated: true);
      serverVersion = next.serverVersion;
      event('connected', {
        'identity': identity,
        'transport': 'LiveKit SFU',
        'mode': nrmEnabled
            ? (proactiveEnabled ? 'amre-proactive' : 'nrm-reactive')
            : 'sdk-baseline',
      });
      stableTimer = Timer(const Duration(seconds: 5), () {
        _retryAttempt = 0;
      });
      connectionStatus = 'Connected';
      schedule();
    } catch (e) {
      if (!_disposed && op == _operation && _wantConnection) {
        event('connection_attempt_failed', {'detail': e.toString()});
        await disconnect(invalidate: false);
        if (_wantConnection && !_disposed && op == _operation) {
          controller = NrmController();
          controller.connect();
          controller.observe(
            const Observation(
              rttMs: 0,
              lossPercent: 0,
              jitterMs: 0,
              reachable: false,
            ),
          );
          queueRetry();
        }
      }
    } finally {
      busy = false;
      changed();
    }
  }

  void recovering(String type) {
    connectionStatus = 'Recovering media path · transmission paused';
    _recoveryStart ??= clock.elapsedMilliseconds;
    unawaited(release());
    controller.timeout(controller.generation);
    event(type);
  }

  void schedule({bool immediate = false}) {
    final generation = ++_pollGeneration;
    monitor?.cancel();
    monitor = Timer(
      Duration(
        milliseconds: immediate
            ? 0
            : talking || hasRemoteAudio
            ? activePollMs
            : idlePollMs,
      ),
      () async {
        final started = clock.elapsed;
        await sample();
        if (!_disposed && room != null && generation == _pollGeneration) {
          final interval = talking || hasRemoteAudio
              ? activePollMs
              : idlePollMs;
          // Sampling time is part of the interval, rather than added to it.
          final remaining = interval - (clock.elapsed - started).inMilliseconds;
          monitor = Timer(
            Duration(milliseconds: remaining.clamp(1, interval)),
            () => schedule(immediate: true),
          );
        }
      },
    );
  }

  bool get hasRemoteAudio =>
      room?.remoteParticipants.values.any(
        (p) => p.audioTrackPublications.any((t) => t.track != null && !t.muted),
      ) ??
      false;
  Future<void> sample() async {
    if (_sampling || room == null) return;
    _sampling = true;
    final activeRoom = room;
    try {
      final reports = <Map<String, Object?>>[];
      final tracks = [
        ?localTrack,
        ...activeRoom!.remoteParticipants.values
            .expand((p) => p.audioTrackPublications)
            .map((p) => p.track)
            .whereType<RemoteAudioTrack>(),
      ];
      final queryStarted = clock.elapsedMicroseconds;
      final batches = await Future.wait(
        tracks.map((track) async {
          final stats = track is LocalAudioTrack
              ? await track.sender?.getStats()
              : await track.receiver?.getStats();
          return stats
                  ?.map(
                    (r) => <String, Object?>{
                      'id': '${track.sid}:${r.id}',
                      'type': r.type,
                      'values': Map<String, Object?>.from(r.values),
                    },
                  )
                  .toList() ??
              <Map<String, Object?>>[];
        }),
      );
      for (final batch in batches) {
        reports.addAll(batch);
      }
      final queryDurationMs = (clock.elapsedMicroseconds - queryStarted) / 1000;
      if (room != activeRoom) return;
      current = {
        ...metrics.sample(reports, clock.elapsedMilliseconds),
        'statsQueryMs': queryDurationMs,
      };
      final rtt = current['rttMs'] as double?,
          loss = current['receiveLossPercent'] as double?;
      if (nrmEnabled && proactiveEnabled && connected) {
        amre.add(
          NetworkPoint(at: clock.elapsed, rttMs: rtt, lossPercent: loss),
        );
        proactivePlan = amre.evaluate(
          now: clock.elapsed,
          deadline: Deadline(
            createdAt: clock.elapsed,
            budget: const Duration(milliseconds: 750),
          ),
        );
        final key =
            '${proactivePlan!.action.name}:${proactivePlan!.unavailable.join(',')}';
        if (_lastProactiveEvent != key) {
          _lastProactiveEvent = key;
          event('amre_plan', {
            'action': proactivePlan!.action.name,
            'reason': proactivePlan!.reason,
            'predictedRttMs': proactivePlan!.predictedRttMs,
            'predictedLossPercent': proactivePlan!.predictedLossPercent,
            'confidenceHeuristic': proactivePlan!.confidence,
            'latestCompletionMs':
                proactivePlan!.latestCompletion.inMilliseconds,
            'unsupportedActions': proactivePlan!.unavailable,
          });
        }
      }

      if (nrmEnabled &&
          connected &&
          ((rtt != null && loss != null) ||
              (rtt ?? 0) > 150 ||
              (loss ?? 0) > 3)) {
        final before = controller.state;
        controller.observe(
          Observation(
            rttMs: rtt ?? 0,
            lossPercent: loss ?? 0,
            jitterMs: (current['jitterMs'] as double?) ?? 0,
            reachable: true,
          ),
          elapsed: clock.elapsed,
        );
        if (before != controller.state) {
          event('policy_transition', {'state': controller.state.name});
        }
      }
      if (nrmEnabled && localTrack != null) {
        await applyBitrate(audioBudget.choose(desiredBitrate, clock.elapsed));
      }
      samples.add({
        ...current,
        'state': controller.state.name,
        'talking': talking,
        'interfaces': interfaces,
        'amreAction': proactivePlan?.action.name,
        'predictedRttMs': proactivePlan?.predictedRttMs,
        'predictedLossPercent': proactivePlan?.predictedLossPercent,
        'confidenceHeuristic': proactivePlan?.confidence,
      });
      if (samples.length > 10000) samples.removeAt(0);
      changed();
    } catch (e) {
      event('stats_error', {'message': e.toString()});
    } finally {
      _sampling = false;
    }
  }

  int get desiredBitrate => controller.suggestedBitrateKbps == 12
      ? 12000
      : proactiveEnabled && proactivePlan?.action == AmreAction.protectAudio
      ? 16000
      : 24000;
  Future<void> applyBitrate(int bps) async {
    final sender = localTrack?.sender;
    if (sender == null || appliedMaxBitrate == bps) return;
    final parameters = sender.parameters;
    final encodings = parameters.encodings;
    if (encodings == null || encodings.isEmpty) {
      event('bitrate_unsupported');
      return;
    }
    for (final encoding in encodings) {
      encoding.maxBitrate = bps;
    }
    final ok = await sender.setParameters(parameters);
    if (!ok) {
      event('bitrate_rejected', {'requestedBps': bps});
      return;
    }
    appliedMaxBitrate = bps;
    event('encoder_limit_applied', {
      'maxBitrateBps': bps,
      'note': 'Encoder limit is not measured wire bitrate',
    });
  }

  Future<void> press() async {
    if (_pressPending || held || !connected || busy) return;
    held = true;
    _pressPending = true;
    event('ptt_pressed', {'transmitReady': false});
    final ticket = ++_ptt;
    final started = clock.elapsedMilliseconds;
    final activeRoom = room!;
    int? grantedEpoch;
    try {
      final grant = await api('floor/acquire', {
        'requestId': '$experimentId-$ticket',
        'budgetMs': floorRequestBudgetMs,
      });
      grantedEpoch = grant['epoch'] as int;
      final leaseDeadline = started + (grant['remainingMs'] as num).floor();
      final startupDeadline = started + speechStartupBudgetMs;
      final deadline = leaseDeadline < startupDeadline
          ? leaseDeadline
          : startupDeadline;
      if (clock.elapsedMilliseconds - started >= floorRequestBudgetMs) {
        event('deadline_expired', {
          'operation': 'floor_request',
          'budgetMs': floorRequestBudgetMs,
        });
        await api('floor/release', {'epoch': grantedEpoch});
        return;
      }
      if (!held || ticket != _ptt || !connected || room != activeRoom) {
        await api('floor/release', {'epoch': grantedEpoch});
        return;
      }
      floorEpoch = grantedEpoch;
      event('floor_granted', {
        'epoch': grantedEpoch,
        'grantDelayMs': clock.elapsedMilliseconds - started,
      });
      // Permission updates travel over signaling separately from the HTTP reply.
      while (!activeRoom.localParticipant!.permissions.canPublish &&
          clock.elapsedMilliseconds < deadline &&
          held &&
          ticket == _ptt) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      if (!held ||
          ticket != _ptt ||
          clock.elapsedMilliseconds >= deadline ||
          !connected) {
        await release();
        return;
      }
      final track = await LocalAudioTrack.create();
      if (!held ||
          ticket != _ptt ||
          clock.elapsedMilliseconds >= deadline ||
          room != activeRoom) {
        await track.stop();
        await api('floor/release', {'epoch': grantedEpoch});
        return;
      }
      localTrack = track;
      await track.disable();
      final publication = await activeRoom.localParticipant!.publishAudioTrack(
        track,
      );
      if (!held ||
          ticket != _ptt ||
          clock.elapsedMilliseconds >= deadline ||
          room != activeRoom) {
        await track.stop();
        await activeRoom.localParticipant?.removePublishedTrack(
          publication.sid,
        );
        await api('floor/release', {'epoch': grantedEpoch});
        return;
      }
      localSid = publication.sid;
      await track.enable();
      if (!held || ticket != _ptt || clock.elapsedMilliseconds >= deadline) {
        event('deadline_expired', {'operation': 'speech_startup'});
        await release();
        return;
      }
      controller.authorizeFloor(grantedEpoch);
      talking = true;
      appliedMaxBitrate = null;
      if (nrmEnabled) {
        await applyBitrate(audioBudget.choose(desiredBitrate, clock.elapsed));
      }
      lease = Timer(
        Duration(
          milliseconds: (leaseDeadline - clock.elapsedMilliseconds).clamp(
            0,
            5000,
          ),
        ),
        () => unawaited(release()),
      );
      event('microphone_published', {
        'epoch': grantedEpoch,
        'startupMs': clock.elapsedMilliseconds - started,
      });
      schedule();
    } catch (e) {
      failure(e);
      await release();
      if (grantedEpoch != null) {
        try {
          await api('floor/release', {'epoch': grantedEpoch});
        } catch (_) {}
      }
    } finally {
      if (!talking) await release();
      _pressPending = false;
      changed();
    }
  }

  Future<void> release() async {
    held = false;
    talking = false;
    ++_ptt;
    lease?.cancel();
    lease = null;
    controller.revokeFloor();
    final track = localTrack,
        sid = localSid,
        epoch = floorEpoch,
        activeRoom = room;
    localTrack = null;
    localSid = null;
    floorEpoch = null;
    appliedMaxBitrate = null;
    changed();
    try {
      if (track != null) await track.stop();
      if (sid != null) {
        await activeRoom?.localParticipant?.removePublishedTrack(sid);
      }
    } catch (e) {
      event('microphone_stop_error', {'message': e.toString()});
    }
    if (epoch != null) {
      try {
        await api('floor/release', {'epoch': epoch});
        event('floor_released', {'epoch': epoch});
      } catch (e) {
        event('release_failed_server_lease_will_expire', {
          'message': e.toString(),
        });
      }
    }
  }

  Future<void> playback() async {
    try {
      await room?.startAudio();
      event('playback_enabled');
    } catch (e) {
      failure(e);
    }
  }

  Future<void> disconnect({bool invalidate = true}) async {
    if (invalidate) {
      ++_operation;
      _wantConnection = false;
      retryTimer?.cancel();
      retryTimer = null;
      _retryAttempt = 0;
      connectionStatus = 'Disconnected';
    }
    stableTimer?.cancel();
    stableTimer = null;
    ++_pollGeneration;
    monitor?.cancel();
    monitor = null;
    if (invalidate) {
      await network?.cancel();
      network = null;
    }
    await release();
    await listener?.dispose();
    listener = null;
    final old = room;
    room = null;
    await old?.disconnect();
    await old?.dispose();
    controller.stop();
    changed();
  }

  Map<String, Object?> get manifest => {
    'schemaVersion': 1,
    'experimentId': experimentId,
    'source': 'real-rtc',
    'mode': nrmEnabled
        ? (proactiveEnabled ? 'amre-proactive' : 'nrm-reactive')
        : 'sdk-baseline',
    'client': 'livekit_client 2.14.0 / flutter_webrtc 1.6.3',
    'serverVersion': serverVersion,
    'activePollMs': activePollMs,
    'idlePollMs': idlePollMs,
    'degradeWindowMs': degradeWindowMs,
    'operatingMode': operatingMode.name,
    'proactiveEnabled': proactiveEnabled,
    'forecastHorizonMs': 750,
    'floorRequestBudgetMs': floorRequestBudgetMs,
    'speechStartupBudgetMs': speechStartupBudgetMs,
    'capabilities': {
      'warmStandby': false,
      'packetDuplication': false,
      'packetDeadlineDrop': false,
      'localOfflineP2p': false,
    },
    'recoveryWindowMs': recoveryWindowMs,
    'encoderUpgradeHoldMs': 2000,
    'metricsScope': 'client-to-SFU RTP; not end-to-end audio latency',
    'unmeasured': [
      'mouthToEarMs',
      'audibleGapMs',
      'battery',
      'cpu',
      'physicalHandoverSuccess',
    ],
    'events': events,
    'samples': samples,
  };
  String get json => const JsonEncoder.withIndent('  ').convert(manifest);
  String get csv {
    const fields = [
      'elapsedMs',
      'statsQueryMs',
      'rttMs',
      'jitterMs',
      'receiveLossPercent',
      'sendBitrateBps',
      'receiveBitrateBps',
      'availableOutgoingBitrateBps',
      'concealedSamplesDelta',
      'state',
      'talking',
      'interfaces',
      'amreAction',
      'predictedRttMs',
      'predictedLossPercent',
      'confidenceHeuristic',
    ];
    String cell(Object? x) => '"${(x ?? '').toString().replaceAll('"', '""')}"';
    return [
      fields.join(','),
      ...samples.map((s) => fields.map((f) => cell(s[f])).join(',')),
    ].join('\n');
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(disconnect().whenComplete(client.close));
    super.dispose();
  }
}
