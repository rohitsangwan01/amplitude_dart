import 'dart:convert';

import '../configuration.dart';
import '../events/base_event.dart';
import '../logger.dart';
import '../platform/event_pipeline.dart';
import '../storage/batch_storage.dart';
import '../utilities/json_util.dart';
import 'analytics_response.dart';
import 'response_handler.dart';

/// Response handling for [BatchStorage], where a batch handle is a batch id.
/// Port of Kotlin's `FileResponseHandler`.
class BatchResponseHandler extends ResponseHandler {
  BatchResponseHandler(this.storage, this.pipeline, this.configuration, this.logger);

  final BatchStorage storage;
  final EventPipeline pipeline;
  final Configuration configuration;
  final Logger logger;

  static final RegExp _insertIdPattern = RegExp(r'"insert_id"\s*:\s*"([^"\\]{36})"');

  List<Map<String, Object?>>? _parse(String eventsString, String id) {
    try {
      return (jsonDecode(eventsString) as List<Object?>).map((e) => (e as Map).cast<String, Object?>()).toList();
    } catch (_) {
      logger.error('Unparseable event batch $id, dropping it.');
      storage.removeBatch(id);
      for (final match in _insertIdPattern.allMatches(eventsString)) {
        storage.removeEventCallback(match.group(1)!);
      }
      return null;
    }
  }

  void _callback(List<BaseEvent> events, int status, String message) {
    for (final event in events) {
      try {
        configuration.callback?.call(event, status, message);
      } catch (e) {
        logger.error('Event callback failed: $e');
      }
      final insertId = event.insertId;
      if (insertId == null) continue;
      final stored = storage.getEventCallback(insertId);
      if (stored == null) continue;
      try {
        stored(event, status, message);
      } catch (e) {
        logger.error('Event callback failed: $e');
      } finally {
        storage.removeEventCallback(insertId);
      }
    }
  }

  @override
  Future<void> handleSuccessResponse(SuccessResponse response, Object events, String eventsString) async {
    final id = events as String;
    logger.debug('Handle response, status: ${response.status.name}');
    if (!await storage.removeBatch(id)) logger.warn('Failed to remove uploaded event batch: $id');
    final parsed = _parse(eventsString, id);
    if (parsed == null) return;
    _callback(parsed.map(JsonUtil.eventFromJson).toList(), HttpStatus.success.statusCode, 'Event sent success.');
  }

  @override
  Future<bool> handleBadRequestResponse(BadRequestResponse response, Object events, String eventsString) async {
    logger.debug('Handle response, status: ${response.status.name}, error: ${response.error}');
    final id = events as String;
    final parsed = _parse(eventsString, id);
    if (parsed == null) return false;
    final list = parsed.map(JsonUtil.eventFromJson).toList();
    if (response.isInvalidApiKeyResponse()) {
      _callback(list, HttpStatus.badRequest.statusCode, response.error);
      await storage.removeBatch(id);
      return false;
    }
    final drop = response.getEventIndicesToDrop();
    final toDrop = <BaseEvent>[];
    final toRetry = <BaseEvent>[];
    for (var i = 0; i < list.length; i++) {
      (drop.contains(i) || response.isEventSilenced(list[i]) ? toDrop : toRetry).add(list[i]);
    }
    if (toDrop.isEmpty) {
      storage.releaseBatch(id);
      return true;
    }
    _callback(toDrop, HttpStatus.badRequest.statusCode, response.error);
    toRetry.forEach(pipeline.put);
    await storage.removeBatch(id);
    return false;
  }

  @override
  Future<void> handlePayloadTooLargeResponse(
      PayloadTooLargeResponse response, Object events, String eventsString) async {
    logger.debug('Handle response, status: ${response.status.name}, error: ${response.error}');
    final id = events as String;
    final parsed = _parse(eventsString, id);
    if (parsed == null) return;
    if (parsed.length == 1) {
      _callback(parsed.map(JsonUtil.eventFromJson).toList(), HttpStatus.payloadTooLarge.statusCode, response.error);
      await storage.removeBatch(id);
      return;
    }
    await storage.splitBatch(id, parsed);
  }

  @override
  Future<void> handleTooManyRequestsResponse(
      TooManyRequestsResponse response, Object events, String eventsString) async {
    logger.debug('Handle response, status: ${response.status.name}, error: ${response.error}');
    storage.releaseBatch(events as String);
  }

  @override
  Future<void> handleTimeoutResponse(TimeoutResponse response, Object events, String eventsString) async {
    logger.debug('Handle response, status: ${response.status.name}');
    storage.releaseBatch(events as String);
  }

  @override
  Future<void> handleFailedResponse(FailedResponse response, Object events, String eventsString) async {
    logger.debug('Handle response, status: ${response.status.name}, error: ${response.error}');
    storage.releaseBatch(events as String);
  }
}
