import '../amplitude.dart';
import '../configuration.dart';
import '../events/base_event.dart';
import '../http/in_memory_response_handler.dart';
import '../http/response_handler.dart';
import '../platform/event_pipeline.dart';
import '../utilities/json_util.dart';
import 'storage.dart';

/// Keeps events and metadata in memory. Nothing survives a restart.
class InMemoryStorage implements Storage {
  final List<BaseEvent> _events = [];
  final Map<String, String> _values = {};

  @override
  Future<void> writeEvent(BaseEvent event) async => _events.add(event);

  @override
  Future<void> write(StorageKey key, String value) async => _values[key.rawValue] = value;

  @override
  Future<void> remove(StorageKey key) async => _values.remove(key.rawValue);

  @override
  Future<String?> read(StorageKey key) async => _values[key.rawValue];

  @override
  Future<void> rollover() async {}

  @override
  Future<List<Object>> readEventsContent() async {
    final batch = List<BaseEvent>.of(_events);
    _events.clear();
    return [batch];
  }

  @override
  Future<String> getEventsString(Object content) async => JsonUtil.eventsToString(content as List<BaseEvent>);

  @override
  ResponseHandler getResponseHandler(EventPipeline pipeline, Configuration configuration) =>
      InMemoryResponseHandler(pipeline, configuration);

  /// Drops every buffered event.
  void removeEvents() => _events.clear();
}

/// Provides an [InMemoryStorage].
class InMemoryStorageProvider implements StorageProvider {
  const InMemoryStorageProvider();

  @override
  Storage getStorage(Amplitude amplitude, {String? prefix}) => InMemoryStorage();
}
