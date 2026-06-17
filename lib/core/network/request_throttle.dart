import 'dart:async';
import 'dart:collection';

/// Throttles async requests to max [minInterval] between executions.
class RequestThrottle {
  RequestThrottle({this.minInterval = const Duration(seconds: 1)});

  final Duration minInterval;
  final Queue<Completer<void>> _queue = Queue();
  bool _processing = false;
  DateTime? _lastRun;

  /// Enqueues [action] and returns its result after throttle delay.
  Future<T> run<T>(Future<T> Function() action) async {
    final completer = Completer<T>();
    _queue.add(Completer<void>()..future.then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    }));
    _processQueue();
    return completer.future;
  }

  Future<void> _processQueue() async {
    if (_processing || _queue.isEmpty) return;
    _processing = true;
    while (_queue.isNotEmpty) {
      final now = DateTime.now();
      if (_lastRun != null) {
        final elapsed = now.difference(_lastRun!);
        if (elapsed < minInterval) {
          await Future<void>.delayed(minInterval - elapsed);
        }
      }
      _lastRun = DateTime.now();
      final item = _queue.removeFirst();
      item.complete();
      await item.future;
    }
    _processing = false;
  }
}
