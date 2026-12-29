import 'dart:convert';

import '../amplitude.dart';
import '../configuration.dart';
import '../events/base_event.dart';
import '../http/batch_response_handler.dart';
import '../http/response_handler.dart';
import '../logger.dart';
import '../platform/event_pipeline.dart';
import '../utilities/json_util.dart';
import '../utilities/serial_queue.dart';
import 'event_batch_store.dart';
import 'key_value_store.dart';
import 'key_value_event_batch_store.dart';
import 'storage.dart';

/// Persistent [Storage] built on an [EventBatchStore] for events and a
/// [KeyValueStore] for metadata. Port of Kotlin's `FileStorage`.
///
/// Batch handles returned by [readEventsContent] are batch id strings.
class BatchStorage implements Storage {
  BatchStorage({
    required this.batches,
    required this.keyValueStore,
    required this.storageKey,
    required this.logger,
  });

  final EventBatchStore batches;
  final KeyValueStore keyValueStore;
  final String storageKey;
  final Logger logger;

  final SerialQueue _queue = SerialQueue();
  final Map<String, EventCallback> _eventCallbacks = {};

  /// Batches handed out by [getEventsString] and not yet released or removed.
  /// Prevents the same batch from being uploaded twice concurrently.
  final Set<String> _inFlight = {};

  String _metaKey(StorageKey key) => 'amplitude.$storageKey.${key.rawValue}';

  @override
  Future<void> writeEvent(BaseEvent event) async {
    final encoded = JsonUtil.eventToString(event);
    await _queue.run(() => batches.append(encoded));
    final callback = event.callback;
    final insertId = event.insertId;
    if (callback != null && insertId != null) _eventCallbacks[insertId] = callback;
  }

  @override
  Future<void> write(StorageKey key, String value) => keyValueStore.setString(_metaKey(key), value);

  @override
  Future<void> remove(StorageKey key) => keyValueStore.remove(_metaKey(key));

  @override
  Future<String?> read(StorageKey key) => keyValueStore.getString(_metaKey(key));

  @override
  Future<void> rollover() => _queue.run(batches.rollover);

  @override
  Future<List<Object>> readEventsContent() => _queue.run(batches.list);

  @override
  Future<String> getEventsString(Object content) => _queue.run(() async {
        final id = content as String;
        if (_inFlight.contains(id)) {
          _inFlight.remove(id);
          return '';
        }
        _inFlight.add(id);
        final valid = <String>[];
        for (final raw in await batches.read(id)) {
          try {
            if (jsonDecode(raw) is Map) valid.add(raw);
          } catch (_) {
            logger.error('Failed to parse event (${raw.length} chars), dropping it.');
          }
        }
        if (valid.isEmpty) {
          logger.debug('No parseable events in batch $id, dropping it.');
          _inFlight.remove(id);
          await batches.remove(id);
          return '';
        }
        return '[${valid.join(',')}]';
      });

  /// Marks batch [id] as no longer being uploaded so it can be retried.
  void releaseBatch(String id) => _inFlight.remove(id);

  Future<bool> removeBatch(String id) => _queue.run(() {
        _inFlight.remove(id);
        return batches.remove(id);
      });

  /// Splits batch [id] in two halves, used after a 413 response.
  Future<void> splitBatch(String id, List<Map<String, Object?>> events) => _queue.run(() {
        _inFlight.remove(id);
        final mid = events.length ~/ 2;
        final encoded = events.map(jsonEncode).toList();
        return batches.split(id, encoded.sublist(0, mid), encoded.sublist(mid));
      });

  EventCallback? getEventCallback(String insertId) => _eventCallbacks[insertId];

  void removeEventCallback(String insertId) => _eventCallbacks.remove(insertId);

  @override
  ResponseHandler getResponseHandler(EventPipeline pipeline, Configuration configuration) =>
      BatchResponseHandler(this, pipeline, configuration, logger);
}

/// Stores everything in a [KeyValueStore]. Used on the web, and handy anywhere
/// a [KeyValueStore] exists (e.g. `shared_preferences`).
class KeyValueStorageProvider implements StorageProvider {
  KeyValueStorageProvider(this.keyValueStoreFactory);

  /// Returns the store to use. Called once per storage.
  final KeyValueStore Function() keyValueStoreFactory;

  @override
  Storage getStorage(Amplitude amplitude, {String? prefix}) {
    final store = keyValueStoreFactory();
    final key = '${prefix ?? 'amplitude-dart'}.${amplitude.configuration.instanceName}';
    return BatchStorage(
      batches: KeyValueEventBatchStore(store, key),
      keyValueStore: store,
      storageKey: key,
      logger: amplitude.logger,
    );
  }
}
