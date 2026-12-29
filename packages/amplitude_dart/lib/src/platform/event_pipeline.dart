import 'dart:async';

import '../amplitude.dart';
import '../events/base_event.dart';
import '../http/analytics_response.dart';
import '../http/http_client.dart';
import '../http/response_handler.dart';
import '../storage/batch_storage.dart';
import '../storage/storage.dart';
import '../utilities/exponential_backoff_retry_handler.dart';
import '../utilities/serial_queue.dart';

/// Writes events to storage and uploads them in batches.
/// Port of `com.amplitude.core.platform.EventPipeline`.
///
/// An upload starts when [Configuration.flushQueueSize] events have been
/// written, when [Configuration.flushIntervalMillis] has passed since the first
/// unsent event, or on [flush]. Failed uploads are retried with backoff.
class EventPipeline {
  EventPipeline(
    this.amplitude, {
    HttpClientInterface? httpClient,
    ExponentialBackoffRetryHandler? retryHandler,
    Storage? storage,
    ResponseHandler? responseHandler,
  })  : httpClient = httpClient ?? amplitude.configuration.httpClient ?? HttpClient(amplitude.configuration, amplitude.logger),
        retryHandler = retryHandler ?? ExponentialBackoffRetryHandler(),
        storage = storage ?? amplitude.storage,
        _overrideResponseHandler = responseHandler;

  static const Duration tooManyRequestsDelay = Duration(seconds: 30);

  final Amplitude amplitude;
  final HttpClientInterface httpClient;
  final ExponentialBackoffRetryHandler retryHandler;
  final Storage storage;
  final ResponseHandler? _overrideResponseHandler;
  late final ResponseHandler responseHandler =
      _overrideResponseHandler ?? storage.getResponseHandler(this, amplitude.configuration);

  /// Divides the flush queue size; incremented after 413 responses.
  int flushSizeDivider = 1;

  final SerialQueue _writeQueue = SerialQueue();
  final SerialQueue _uploadQueue = SerialQueue();
  int _eventCount = 0;
  bool _running = false;
  Timer? _flushTimer;
  Timer? _backoffTimer;

  bool get _offline => amplitude.configuration.offline == true;

  int get _flushCount {
    final count = amplitude.configuration.flushQueueSize ~/ flushSizeDivider;
    return count == 0 ? 1 : count;
  }

  void start() => _running = true;

  /// Stops scheduled uploads and retries. Events already stored are kept.
  void stop() {
    _running = false;
    _flushTimer?.cancel();
    _flushTimer = null;
    _backoffTimer?.cancel();
    _backoffTimer = null;
  }

  /// Queues [event] for storage and upload.
  void put(BaseEvent event) {
    event.attempts += 1;
    unawaited(_writeQueue.run(() async {
      try {
        await storage.writeEvent(event);
      } catch (e) {
        amplitude.logger.error('Error when writing event to pipeline: $e');
      }
      if (_offline || !_running) return;
      _eventCount++;
      if (_eventCount >= _flushCount) {
        _eventCount = 0;
        unawaited(_triggerUpload());
      } else {
        _schedule();
      }
    }));
  }

  /// Uploads everything written so far. Completes when that upload attempt is done.
  ///
  /// Does nothing while offline or while waiting to retry a failed upload.
  Future<void> flush() async {
    await _writeQueue.run(() {});
    if (_offline || !_running) return;
    _eventCount = 0;
    await _triggerUpload();
  }

  void _schedule() {
    if (_flushTimer != null || !_running) return;
    _flushTimer = Timer(Duration(milliseconds: amplitude.configuration.flushIntervalMillis), () {
      _flushTimer = null;
      unawaited(flush());
    });
  }

  void _backoff(Duration delay) {
    _backoffTimer?.cancel();
    _backoffTimer = Timer(delay, () {
      _backoffTimer = null;
      if (_running) unawaited(_triggerUpload());
    });
  }

  Future<void> _triggerUpload() => _uploadQueue.run(_upload);

  Future<void> _upload() async {
    if (_backoffTimer != null) return;
    try {
      await storage.rollover();
    } catch (e) {
      amplitude.logger.warn('Event storage rollover failed: $e');
    }
    final List<Object> batches;
    try {
      batches = await storage.readEventsContent();
    } catch (e) {
      amplitude.logger.error('Error when reading events: $e');
      return;
    }
    for (final batch in batches) {
      try {
        final eventsString = await storage.getEventsString(batch);
        if (eventsString.isEmpty) continue;
        final AnalyticsResponse response;
        try {
          response = await httpClient.upload(eventsString);
        } catch (e) {
          if (storage is BatchStorage && batch is String) (storage as BatchStorage).releaseBatch(batch);
          rethrow;
        }
        final shouldRetry = await responseHandler.handle(response, batch, eventsString);
        if (response is BadRequestResponse && response.isInvalidApiKeyResponse()) {
          amplitude.logger.error("Invalid API key. Don't retry.");
          break;
        }
        if (shouldRetry == true) {
          _backoff(response is TooManyRequestsResponse ? tooManyRequestsDelay : retryHandler.nextDelay());
          break;
        }
        retryHandler.reset();
      } catch (e, s) {
        amplitude.logger.error('Error when uploading event: $e\n$s');
      }
    }
  }
}
