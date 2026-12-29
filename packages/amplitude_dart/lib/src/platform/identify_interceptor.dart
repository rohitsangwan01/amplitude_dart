import 'dart:async';
import 'dart:convert';

import '../amplitude.dart';
import '../constants.dart';
import '../events/base_event.dart';
import '../events/identify.dart';
import '../storage/batch_storage.dart';
import '../storage/in_memory_storage.dart';
import '../storage/storage.dart';
import '../utilities/json_util.dart';
import '../utilities/serial_queue.dart';

/// Merges consecutive `$set`-only identify events into one, to reduce volume.
/// Port of Kotlin's `IdentifyInterceptor`.
///
/// Intercepted identifies are held in [storage] until a non-intercepted event
/// arrives, the identity changes, the destination flushes, or
/// [Configuration.identifyBatchIntervalMillis] passes.
class IdentifyInterceptor {
  IdentifyInterceptor(this.storage, this.amplitude, this.enqueue) : _handler = _handlerFor(storage, amplitude);

  final Storage storage;
  final Amplitude amplitude;

  /// Sends an event to the upload pipeline.
  final void Function(BaseEvent event) enqueue;
  final _InterceptStorageHandler? _handler;
  final SerialQueue _queue = SerialQueue();
  bool _transferScheduled = false;
  bool _identitySet = false;
  String? _userId;
  String? _deviceId;

  static _InterceptStorageHandler? _handlerFor(Storage storage, Amplitude amplitude) {
    if (storage is BatchStorage) return _BatchInterceptHandler(storage, amplitude);
    if (storage is InMemoryStorage) return _InMemoryInterceptHandler(storage);
    amplitude.logger.warn('Custom storage, identify intercept not started');
    return null;
  }

  /// Returns the event to send now, or `null` if it was intercepted.
  Future<BaseEvent?> intercept(BaseEvent event) => _queue.run(() => _intercept(event));

  /// Intercepts [event] and, unless it was held back, enqueues it, keeping
  /// events in order relative to transfers.
  Future<void> interceptAndEnqueue(BaseEvent event) => _queue.run(() async {
        final result = await _intercept(event);
        if (result != null) enqueue(result);
      });

  /// Sends the merged intercepted identify, if any.
  Future<void> transferInterceptedIdentify() => _queue.run(_transfer);

  Future<BaseEvent?> _intercept(BaseEvent event) async {
    final handler = _handler;
    if (handler == null) return event;
    if (_isIdentityUpdated(event)) await _transfer();
    switch (event.eventType) {
      case Constants.identifyEvent:
        if (_isActionOnly(event, IdentifyOperation.set) && !_isSetGroups(event)) {
          try {
            await storage.writeEvent(event);
          } catch (e) {
            amplitude.logger.error('Error when intercepting identifies: $e');
          }
          _scheduleTransfer();
          return null;
        }
        if (_isActionOnly(event, IdentifyOperation.clearAll)) {
          await handler.clear();
          return event;
        }
        await _transfer();
        return event;
      case Constants.groupIdentifyEvent:
        return event;
      default:
        await _transfer();
        return event;
    }
  }

  Future<void> _transfer() async {
    final event = await _handler?.getTransferIdentifyEvent();
    if (event != null) enqueue(event);
  }

  void _scheduleTransfer() {
    if (_transferScheduled) return;
    _transferScheduled = true;
    Timer(Duration(milliseconds: amplitude.configuration.identifyBatchIntervalMillis), () async {
      try {
        await transferInterceptedIdentify();
      } finally {
        _transferScheduled = false;
      }
    });
  }

  bool _isActionOnly(BaseEvent event, IdentifyOperation action) {
    final props = event.userProperties;
    return props != null && props.length == 1 && props.containsKey(action.operationType);
  }

  bool _isSetGroups(BaseEvent event) => event.groups?.isNotEmpty ?? false;

  bool _isIdentityUpdated(BaseEvent event) {
    if (!_identitySet) {
      _identitySet = true;
      _userId = event.userId;
      _deviceId = event.deviceId;
      return true;
    }
    var updated = false;
    if (_userId != event.userId) {
      _userId = event.userId;
      updated = true;
    }
    if (_deviceId != event.deviceId) {
      _deviceId = event.deviceId;
      updated = true;
    }
    return updated;
  }
}

Map<String, Object?> _setOperations(BaseEvent event) {
  final set = event.userProperties?[IdentifyOperation.set.operationType];
  if (set is! Map) return {};
  return Map<String, Object?>.from(set)..removeWhere((_, v) => v == null);
}

Map<String, Object?> _mergeIdentifyList(Iterable<BaseEvent> events) {
  final merged = <String, Object?>{};
  for (final event in events) {
    merged.addAll(_setOperations(event));
  }
  return merged;
}

abstract class _InterceptStorageHandler {
  Future<BaseEvent?> getTransferIdentifyEvent();
  Future<void> clear();
}

class _InMemoryInterceptHandler implements _InterceptStorageHandler {
  _InMemoryInterceptHandler(this.storage);
  final InMemoryStorage storage;

  @override
  Future<BaseEvent?> getTransferIdentifyEvent() async {
    final content = await storage.readEventsContent();
    if (content.isEmpty) return null;
    final events = content.first as List<BaseEvent>;
    if (events.isEmpty) return null;
    final first = events.first;
    final merged = _setOperations(first)..addAll(_mergeIdentifyList(events.skip(1)));
    first.userProperties![IdentifyOperation.set.operationType] = merged;
    return first;
  }

  @override
  Future<void> clear() async => storage.removeEvents();
}

class _BatchInterceptHandler implements _InterceptStorageHandler {
  _BatchInterceptHandler(this.storage, this.amplitude);
  final BatchStorage storage;
  final Amplitude amplitude;

  @override
  Future<BaseEvent?> getTransferIdentifyEvent() async {
    await storage.rollover();
    final ids = (await storage.readEventsContent()).cast<String>();
    if (ids.isEmpty) return null;
    BaseEvent? event;
    Map<String, Object?>? merged;
    for (final id in ids) {
      try {
        final eventsString = await storage.getEventsString(id);
        if (eventsString.isEmpty) continue;
        final events = (jsonDecode(eventsString) as List<Object?>)
            .map((e) => JsonUtil.eventFromJson((e as Map).cast<String, Object?>()))
            .toList();
        if (events.isEmpty) continue;
        event ??= events.first;
        merged = {...?merged, ..._mergeIdentifyList(events)};
      } catch (e) {
        amplitude.logger.warn('Identify merge error: $e');
      } finally {
        if (!await storage.removeBatch(id)) {
          amplitude.logger.warn('Unable to remove consumed identify batch $id');
        }
      }
    }
    if (event == null) return null;
    (event.userProperties ??= {})[IdentifyOperation.set.operationType] = merged ?? <String, Object?>{};
    return event;
  }

  @override
  Future<void> clear() async {
    await storage.rollover();
    for (final id in (await storage.readEventsContent()).cast<String>()) {
      await storage.removeBatch(id);
    }
  }
}
