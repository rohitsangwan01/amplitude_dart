import 'dart:math';

/// Upload retry backoff: 1s, 8s, 32s, 128s, then 300s forever, each jittered
/// by ±50%. Call [reset] after a successful upload.
class ExponentialBackoffRetryHandler {
  ExponentialBackoffRetryHandler({Random? random}) : _random = random ?? Random();

  static const List<int> delaysInMs = [1000, 8000, 32000, 128000, 300000];

  final Random _random;
  int attempt = 0;

  /// Returns the delay for the current attempt and advances to the next one.
  Duration nextDelay() {
    final base = delaysInMs[min(attempt, delaysInMs.length - 1)];
    attempt++;
    return Duration(milliseconds: base ~/ 2 + _random.nextInt(base + 1));
  }

  void reset() => attempt = 0;
}
