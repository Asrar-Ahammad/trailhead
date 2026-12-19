import 'dart:async';

typedef WorkoutNotification = ({String title, String text});

/// Avoid sending identical GPS and timer updates. If the platform is busy,
/// send the latest visible values as soon as the previous update finishes.
class WorkoutNotificationUpdates {
  WorkoutNotificationUpdates(this._send);
  final Future<bool> Function(WorkoutNotification) _send;
  WorkoutNotification? _sent;
  WorkoutNotification? _latest;
  bool _busy = false;
  bool _closed = false;

  void update(WorkoutNotification notification) {
    if (_closed) return;
    _latest = notification;
    if (!_busy) unawaited(_flush());
  }

  Future<void> _flush() async {
    _busy = true;
    try {
      while (!_closed && _latest != null) {
        final next = _latest!;
        _latest = null;
        if (_sent == next) continue;
        try {
          if (await _send(next)) _sent = next;
        } catch (_) {
          // Keep the last successful value so the next sample can retry.
        }
      }
    } finally {
      _busy = false;
    }
  }

  void close() {
    _closed = true;
    _latest = null;
  }
}
