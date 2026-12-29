import 'dart:async';

import '../configuration.dart';
import '../events/base_event.dart';
import '../platform/event_pipeline.dart';
import 'analytics_response.dart';
import 'response_handler.dart';

/// Response handling for `InMemoryStorage`, where a batch is a `List<BaseEvent>`.
class InMemoryResponseHandler extends ResponseHandler {
  InMemoryResponseHandler(this.pipeline, this.configuration);

  static const Duration backOff = Duration(seconds: 30);

  final EventPipeline pipeline;
  final Configuration configuration;

  void _callback(List<BaseEvent> events, int status, String message) {
    for (final event in events) {
      configuration.callback?.call(event, status, message);
      event.callback?.call(event, status, message);
    }
  }

  void _later(List<BaseEvent> events) {
    if (events.isEmpty) return;
    Timer(backOff, () => events.forEach(pipeline.put));
  }

  @override
  Future<void> handleSuccessResponse(SuccessResponse response, Object events, String eventsString) async =>
      _callback(events as List<BaseEvent>, HttpStatus.success.statusCode, 'Event sent success.');

  @override
  Future<bool> handleBadRequestResponse(BadRequestResponse response, Object events, String eventsString) async {
    final list = events as List<BaseEvent>;
    if (response.isInvalidApiKeyResponse()) {
      _callback(list, HttpStatus.badRequest.statusCode, response.error);
      return false;
    }
    final drop = response.getEventIndicesToDrop();
    final toDrop = <BaseEvent>[];
    final toRetry = <BaseEvent>[];
    for (var i = 0; i < list.length; i++) {
      (drop.contains(i) || response.isEventSilenced(list[i]) ? toDrop : toRetry).add(list[i]);
    }
    _callback(toDrop, HttpStatus.badRequest.statusCode, response.error);
    toRetry.forEach(pipeline.put);
    return toDrop.isEmpty;
  }

  @override
  Future<void> handlePayloadTooLargeResponse(
      PayloadTooLargeResponse response, Object events, String eventsString) async {
    final list = events as List<BaseEvent>;
    if (list.length == 1) {
      _callback(list, HttpStatus.payloadTooLarge.statusCode, response.error);
      return;
    }
    pipeline.flushSizeDivider++;
    _later(list);
  }

  @override
  Future<void> handleTooManyRequestsResponse(
      TooManyRequestsResponse response, Object events, String eventsString) async {
    final list = events as List<BaseEvent>;
    final toDrop = <BaseEvent>[];
    final retryNow = <BaseEvent>[];
    final retryLater = <BaseEvent>[];
    for (var i = 0; i < list.length; i++) {
      final event = list[i];
      if (response.isEventExceedDailyQuota(event)) {
        toDrop.add(event);
      } else if (response.throttledEvents.contains(i)) {
        retryLater.add(event);
      } else {
        retryNow.add(event);
      }
    }
    _callback(toDrop, HttpStatus.tooManyRequests.statusCode, response.error);
    retryNow.forEach(pipeline.put);
    _later(retryLater);
  }

  @override
  Future<void> handleTimeoutResponse(TimeoutResponse response, Object events, String eventsString) async =>
      _later(events as List<BaseEvent>);

  @override
  Future<void> handleFailedResponse(FailedResponse response, Object events, String eventsString) async {
    final list = events as List<BaseEvent>;
    final toDrop = list.where((e) => e.attempts >= configuration.flushMaxRetries).toList();
    _callback(toDrop, HttpStatus.failed.statusCode, response.error);
    list.where((e) => e.attempts < configuration.flushMaxRetries).forEach(pipeline.put);
  }
}
