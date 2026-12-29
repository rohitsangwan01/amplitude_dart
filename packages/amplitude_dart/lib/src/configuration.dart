import 'constants.dart';
import 'events/base_event.dart';
import 'events/plan.dart';
import 'http/http_client.dart';
import 'identity/identity_storage.dart';
import 'logger.dart';
import 'storage/in_memory_storage.dart';
import 'storage/storage.dart';

/// Amplitude data center.
enum ServerZone { us, eu }

/// Configuration for an Amplitude instance. Port of `com.amplitude.core.Configuration`.
class Configuration {
  Configuration({
    required this.apiKey,
    this.flushQueueSize = defaultFlushQueueSize,
    this.flushIntervalMillis = defaultFlushIntervalMillis,
    this.instanceName = defaultInstance,
    this.optOut = false,
    StorageProvider? storageProvider,
    LoggerProvider? loggerProvider,
    this.minIdLength,
    this.partnerId,
    this.callback,
    this.flushMaxRetries = defaultFlushMaxRetries,
    this.useBatch = false,
    this.serverZone = ServerZone.us,
    this.serverUrl,
    this.plan,
    this.ingestionMetadata,
    this.identifyBatchIntervalMillis = defaultIdentifyBatchIntervalMillis,
    StorageProvider? identifyInterceptStorageProvider,
    IdentityStorageProvider? identityStorageProvider,
    this.offline = false,
    this.deviceId,
    this.sessionId,
    this.httpClient,
    this.enableRequestBodyCompression = false,
  })  : storageProvider = storageProvider ?? const InMemoryStorageProvider(),
        loggerProvider = loggerProvider ?? ConsoleLoggerProvider(),
        identifyInterceptStorageProvider = identifyInterceptStorageProvider ?? const InMemoryStorageProvider(),
        identityStorageProvider = identityStorageProvider ?? const InMemoryIdentityStorageProvider();

  static const int defaultFlushQueueSize = 30;
  static const int defaultFlushIntervalMillis = 30 * 1000;
  static const int defaultFlushMaxRetries = 5;
  static const String defaultInstance = r'$default_instance';
  static const int defaultIdentifyBatchIntervalMillis = 30 * 1000;

  final String apiKey;

  /// Events are uploaded once this many are queued.
  int flushQueueSize;

  /// Queued events are uploaded at least this often.
  int flushIntervalMillis;
  String instanceName;
  bool optOut;
  StorageProvider storageProvider;
  LoggerProvider loggerProvider;
  int? minIdLength;
  String? partnerId;

  /// Called for every event once its upload finishes (or fails permanently).
  EventCallback? callback;

  /// Only used by in-memory storage: failed events are dropped after this many attempts.
  int flushMaxRetries;
  bool useBatch;
  ServerZone serverZone;
  String? serverUrl;
  Plan? plan;
  IngestionMetadata? ingestionMetadata;

  /// Identify events that only `$set` are merged and sent at most this often.
  int identifyBatchIntervalMillis;
  StorageProvider identifyInterceptStorageProvider;
  IdentityStorageProvider identityStorageProvider;

  /// When `true`, events are stored but not uploaded.
  bool? offline;
  String? deviceId;
  int? sessionId;
  HttpClientInterface? httpClient;
  bool enableRequestBodyCompression;

  bool isValid() =>
      apiKey.trim().isNotEmpty &&
      flushQueueSize > 0 &&
      flushIntervalMillis > 0 &&
      (minIdLength == null || minIdLength! > 0);

  /// Custom server URLs may not support gzip, so they only get it when
  /// [enableRequestBodyCompression] is set.
  bool shouldCompressUploadBody() =>
      (serverUrl != null && serverUrl!.trim().isNotEmpty) ? enableRequestBodyCompression : true;

  String getApiHost() {
    final url = serverUrl;
    if (url != null && url.trim().isNotEmpty) return url;
    if (serverZone == ServerZone.eu) return useBatch ? Constants.euBatchApiHost : Constants.euDefaultApiHost;
    return useBatch ? Constants.batchApiHost : Constants.defaultApiHost;
  }
}
