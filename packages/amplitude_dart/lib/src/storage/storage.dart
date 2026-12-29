import '../amplitude.dart';
import '../configuration.dart';
import '../events/base_event.dart';
import '../http/response_handler.dart';
import '../platform/event_pipeline.dart';

/// Keys for values persisted by [Storage].
enum StorageKey {
  lastEventId('last_event_id'),
  previousSessionId('previous_session_id'),
  lastEventTime('last_event_time'),
  optOut('opt_out'),
  events('events'),
  appVersion('app_version'),
  appBuild('app_build');

  const StorageKey(this.rawValue);
  final String rawValue;
}

/// Storage for events waiting to be uploaded and for SDK metadata.
///
/// Ported from `com.amplitude.core.Storage`; every operation is async in Dart.
abstract class Storage {
  Future<void> writeEvent(BaseEvent event);
  Future<void> write(StorageKey key, String value);
  Future<void> remove(StorageKey key);
  Future<String?> read(StorageKey key);

  /// Closes the batch currently being written so it can be uploaded.
  Future<void> rollover();

  /// Opaque handles to each batch ready for upload.
  Future<List<Object>> readEventsContent();

  /// The JSON array of events for a batch handle, or `""` if there is nothing to send.
  Future<String> getEventsString(Object content);

  ResponseHandler getResponseHandler(EventPipeline pipeline, Configuration configuration);
}

/// Creates a [Storage] for an Amplitude instance.
abstract class StorageProvider {
  /// [prefix] distinguishes multiple storages of one instance, e.g. identify intercepts.
  Storage getStorage(Amplitude amplitude, {String? prefix});
}
