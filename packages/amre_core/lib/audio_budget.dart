// SPDX-License-Identifier: Apache-2.0
/// Downgrade immediately; require a stable interval before raising bitrate.
/// This bounds encoder reconfiguration during oscillating quality estimates.
class AudioBudget {
  AudioBudget({this.recoveryHold = const Duration(seconds: 2)});
  final Duration recoveryHold;
  int? _applied, _pending;
  Duration? _since;
  int choose(int requested, Duration now) {
    if (_applied == null || requested < _applied!) {
      _pending = null;
      _since = null;
      return _applied = requested;
    }
    if (requested == _applied) {
      _pending = null;
      _since = null;
      return _applied!;
    }
    if (_pending != requested) {
      _pending = requested;
      _since = now;
    }
    if (now - _since! >= recoveryHold) {
      _applied = requested;
      _pending = null;
      _since = null;
    }
    return _applied!;
  }
}
