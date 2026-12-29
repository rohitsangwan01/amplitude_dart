import 'dart:convert';

import 'package:amplitude_dart/amplitude_dart.dart';

/// Records uploads and replies with queued status codes (default 200).
class FakeHttpClient implements HttpClientInterface {
  final List<List<Map<String, Object?>>> uploads = [];
  final List<(int, String?)> responses = [];

  List<Map<String, Object?>> get allEvents => uploads.expand((e) => e).toList();

  void respond(int code, [Map<String, Object?>? body]) => responses.add((code, body == null ? null : jsonEncode(body)));

  @override
  Future<AnalyticsResponse> upload(String events, {String? diagnostics}) async {
    uploads.add((jsonDecode(events) as List).cast<Map<String, Object?>>());
    final (code, body) = responses.isEmpty ? (200, null) : responses.removeAt(0);
    return AnalyticsResponse.create(code, body);
  }
}

class SilentLoggerProvider implements LoggerProvider {
  @override
  Logger getLogger(String instanceName) => ConsoleLogger(logMode: LogMode.off);
}

Configuration testConfig(FakeHttpClient http, {
  int flushQueueSize = 30,
  int flushIntervalMillis = 30000,
  StorageProvider? storageProvider,
  StorageProvider? identifyInterceptStorageProvider,
  IdentityStorageProvider? identityStorageProvider,
  String? deviceId,
  String instanceName = 'test',
}) =>
    Configuration(
      apiKey: 'test-api-key',
      httpClient: http,
      flushQueueSize: flushQueueSize,
      flushIntervalMillis: flushIntervalMillis,
      storageProvider: storageProvider,
      identifyInterceptStorageProvider: identifyInterceptStorageProvider,
      identityStorageProvider: identityStorageProvider,
      loggerProvider: SilentLoggerProvider(),
      deviceId: deviceId,
      instanceName: instanceName,
    );

/// Records plugin callbacks.
class RecordingPlugin extends Plugin {
  RecordingPlugin([this.pluginType = PluginType.enrichment]);
  final PluginType pluginType;
  final List<String> calls = [];
  final List<BaseEvent> events = [];

  @override
  PluginType get type => pluginType;

  @override
  BaseEvent? execute(BaseEvent event) {
    events.add(event);
    return event;
  }

  @override
  void onUserIdChanged(String? userId) => calls.add('userId:$userId');
  @override
  void onDeviceIdChanged(String? deviceId) => calls.add('deviceId:$deviceId');
  @override
  void onIdentityChanged(AnalyticsIdentity identity) => calls.add('identity:${identity.userId}');
  @override
  void onOptOutChanged(bool optOut) => calls.add('optOut:$optOut');
  @override
  void onReset() => calls.add('reset');
}
