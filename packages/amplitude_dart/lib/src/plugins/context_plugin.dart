import 'package:uuid/uuid.dart';

import '../amplitude.dart';
import '../constants.dart';
import '../events/base_event.dart';
import '../events/plan.dart';
import '../platform/plugin.dart';

const Uuid _uuid = Uuid();

/// Fills in ids, insert id, library and configuration defaults on every event.
class ContextPlugin extends Plugin {
  static const String _randomDeviceIdSuffix = 'R';

  /// A random device id: a v4 UUID followed by `R`.
  static String generateRandomDeviceId() => '${_uuid.v4()}$_randomDeviceIdSuffix';

  /// A new v4 UUID for `insert_id`.
  static String generateInsertId() => _uuid.v4();

  @override
  PluginType get type => PluginType.before;

  /// The `library` value sent with each event.
  String get library => '${Constants.sdkLibrary}/${Constants.sdkVersion}';

  @override
  void setup(Amplitude amplitude) {
    super.setup(amplitude);
    final deviceId = amplitude.configuration.deviceId;
    if (deviceId != null) setDeviceId(deviceId);
  }

  void setDeviceId(String deviceId) => amplitude.setDeviceId(deviceId);

  @override
  BaseEvent? execute(BaseEvent event) {
    applyContextData(event);
    return event;
  }

  void applyContextData(BaseEvent event) {
    final configuration = amplitude.configuration;
    event.timestamp ??= DateTime.now().millisecondsSinceEpoch;
    event.insertId ??= generateInsertId();
    event.library ??= library;
    if (event.userId == null || event.deviceId == null) {
      final identity = amplitude.identity;
      event.userId ??= identity.userId;
      event.deviceId ??= identity.deviceId;
    }
    event.partnerId ??= configuration.partnerId;
    event.ip ??= r'$remote';
    event.plan ??= configuration.plan?.clone();
    event.ingestionMetadata ??= configuration.ingestionMetadata?.clone();
  }
}

/// Reads Ampli ingestion metadata from `event.extra['ampli']`.
class GetAmpliExtrasPlugin extends Plugin {
  static const String ampli = 'ampli';

  @override
  PluginType get type => PluginType.enrichment;

  @override
  BaseEvent? execute(BaseEvent event) {
    final extra = event.extra?[ampli];
    if (extra is Map && extra['ingestionMetadata'] is Map) {
      final metadata = extra['ingestionMetadata'] as Map;
      event.ingestionMetadata = IngestionMetadata(
        sourceName: metadata['sourceName'] as String?,
        sourceVersion: metadata['sourceVersion'] as String?,
      );
    }
    return event;
  }
}
