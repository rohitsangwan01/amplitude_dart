import 'package:amplitude_dart/amplitude_dart.dart' as core;

import '../amplitude.dart';
import '../configuration.dart';
import '../constants.dart';

/// Adds device and app context to events. Port of `AndroidContextPlugin`.
///
/// Device id resolution: configured id, then the persisted id, then a new
/// random id.
class FlutterContextPlugin extends core.ContextPlugin {
  @override
  String get library => '${FlutterConstants.sdkLibrary}/${FlutterConstants.sdkVersion}';

  @override
  void setup(core.Amplitude amplitude) {
    super.setup(amplitude);
    if (amplitude.configuration.deviceId == null && amplitude.getDeviceId() == null) {
      setDeviceId(core.ContextPlugin.generateRandomDeviceId());
    }
  }

  @override
  void applyContextData(core.BaseEvent event) {
    final configuration = amplitude.configuration as Configuration;
    final options = configuration.trackingOptions;
    final context = (amplitude as Amplitude).deviceContext;
    event.timestamp ??= DateTime.now().millisecondsSinceEpoch;
    event.insertId ??= core.ContextPlugin.generateInsertId();
    event.library ??= library;
    if (event.userId == null || event.deviceId == null) {
      final identity = amplitude.identity;
      event.userId ??= identity.userId;
      event.deviceId ??= identity.deviceId;
    }
    if (options.shouldTrack(TrackingOptions.versionName)) event.versionName ??= context.versionName;
    if (options.shouldTrack(TrackingOptions.osName)) event.osName ??= context.osName;
    if (options.shouldTrack(TrackingOptions.osVersion)) event.osVersion ??= context.osVersion;
    if (options.shouldTrack(TrackingOptions.deviceBrand)) event.deviceBrand ??= context.deviceBrand;
    if (options.shouldTrack(TrackingOptions.deviceManufacturer)) {
      event.deviceManufacturer ??= context.deviceManufacturer;
    }
    if (options.shouldTrack(TrackingOptions.deviceModel)) event.deviceModel ??= context.deviceModel;
    if (options.shouldTrack(TrackingOptions.ipAddress)) event.ip ??= r'$remote';
    if (options.shouldTrack(TrackingOptions.language)) event.language ??= context.language;
    if (options.shouldTrack(TrackingOptions.platform)) event.platform ??= context.platform;
    event.partnerId ??= configuration.partnerId;
    event.plan ??= configuration.plan?.clone();
    event.ingestionMetadata ??= configuration.ingestionMetadata?.clone();
  }
}
