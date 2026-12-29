/// Pure Dart Amplitude analytics SDK, ported from Amplitude-Kotlin's analytics-core.
///
/// Works on the Dart VM and the web. For file-backed persistence on the VM,
/// also import `package:amplitude_dart/io.dart`.
library;

export 'src/amplitude.dart';
export 'src/configuration.dart';
export 'src/constants.dart';
export 'src/events/base_event.dart';
export 'src/events/identify.dart';
export 'src/events/plan.dart';
export 'src/events/revenue.dart';
export 'src/http/analytics_response.dart';
export 'src/http/http_client.dart' show HttpClientInterface, HttpClient, AnalyticsRequest;
export 'src/http/response_handler.dart';
export 'src/identity/identity_manager.dart';
export 'src/identity/identity_storage.dart';
export 'src/identity/state.dart' show AnalyticsIdentity, AmplitudeState, IdentitySnapshot;
export 'src/logger.dart';
export 'src/platform/event_pipeline.dart';
export 'src/platform/plugin.dart';
export 'src/platform/timeline.dart';
export 'src/plugins/amplitude_destination.dart';
export 'src/plugins/context_plugin.dart';
export 'src/storage/batch_storage.dart';
export 'src/storage/event_batch_store.dart';
export 'src/storage/in_memory_storage.dart';
export 'src/storage/key_value_event_batch_store.dart';
export 'src/storage/key_value_store.dart';
export 'src/storage/storage.dart';
export 'src/utilities/exponential_backoff_retry_handler.dart';
export 'src/utilities/json_util.dart' show JsonUtil;
export 'src/utilities/serial_queue.dart';
