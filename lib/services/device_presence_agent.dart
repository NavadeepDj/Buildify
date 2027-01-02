import 'dart:async';
import 'dart:math';

import 'device_enrollment_service.dart';

typedef PresenceSchedule =
    void Function() Function(Duration delay, void Function() action);

/// One in-flight heartbeat, bounded jitter/backoff, and no publishing while the
/// app is suspended. A timer reports app connectivity, not model availability.
class DevicePresenceAgent {
  DevicePresenceAgent({
    required this.send,
    PresenceSchedule? schedule,
    double Function()? jitter,
  }) : _schedule = schedule ?? _timer,
       _jitter = jitter ?? Random().nextDouble;
  final Future<bool> Function() send;
  final PresenceSchedule _schedule;
  final double Function() _jitter;
  void Function()? _cancel;
  bool _disposed = false;
  bool _active = false;
  bool _running = false;
  bool _rejected = false;
  int _failures = 0;

  static void Function() _timer(Duration delay, void Function() action) {
    final timer = Timer(delay, action);
    return timer.cancel;
  }

  void setActive(bool active) {
    if (_disposed || _active == active) return;
    _active = active;
    _cancel?.call();
    _cancel = null;
    if (active) {
      _rejected = false;
      _failures = 0;
      unawaited(_tick());
    }
  }

  void retryAfterEnrollment() {
    _rejected = false;
    _failures = 0;
    _cancel?.call();
    if (_active) unawaited(_tick());
  }

  Future<void> _tick() async {
    if (_disposed || !_active || _running || _rejected) return;
    _running = true;
    try {
      await send();
      _failures = 0;
    } on DeviceEnrollmentFailure catch (error) {
      if ({401, 403, 404}.contains(error.statusCode)) _rejected = true;
      _failures++;
    } catch (_) {
      _failures++;
    } finally {
      _running = false;
      if (!_disposed && _active && !_rejected) {
        final base =
            _failures == 0
                ? 30
                : min(120, 30 * pow(2, min(_failures, 2))).toInt();
        _cancel = _schedule(
          Duration(milliseconds: ((base + _jitter() * 5) * 1000).round()),
          () => unawaited(_tick()),
        );
      }
    }
  }

  void dispose() {
    _disposed = true;
    _cancel?.call();
  }
}
