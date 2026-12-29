import 'dart:async';

/// Runs async tasks one at a time, in submission order.
///
/// Replaces Kotlin's `limitedParallelism(1)` dispatchers and `Mutex` locks.
class SerialQueue {
  Future<void> _tail = Future<void>.value();

  /// Schedules [task] after every previously scheduled task.
  Future<T> run<T>(FutureOr<T> Function() task) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        completer.complete(await task());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }
}
