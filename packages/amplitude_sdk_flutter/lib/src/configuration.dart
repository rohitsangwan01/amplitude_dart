import 'package:amplitude_dart/amplitude_dart.dart' as core;

import 'flutter_logger.dart';
import 'storage/default_storage.dart';

/// Events the SDK can track automatically.
enum AutocaptureOption {
  /// `session_start` / `session_end` events.
  sessions,

  /// `[Amplitude] Application Installed/Updated/Opened/Backgrounded` events.
  appLifecycles,

  /// `[Amplitude] Screen Viewed` events from [AmplitudeNavigatorObserver].
  screenViews;

  static const Set<AutocaptureOption> all = {sessions, appLifecycles, screenViews};
}

/// Turns off collection of individual device context fields.
///
/// ```dart
/// TrackingOptions()
///   ..disableIpAddress()
///   ..disableDeviceModel();
/// ```
class TrackingOptions {
  static const String versionName = 'version_name';
  static const String osName = 'os_name';
  static const String osVersion = 'os_version';
  static const String deviceBrand = 'device_brand';
  static const String deviceManufacturer = 'device_manufacturer';
  static const String deviceModel = 'device_model';
  static const String ipAddress = 'ip_address';
  static const String language = 'language';
  static const String platform = 'platform';

  final Set<String> disabledFields = {};

  TrackingOptions _disable(String field) {
    disabledFields.add(field);
    return this;
  }

  TrackingOptions disableVersionName() => _disable(versionName);
  TrackingOptions disableOsName() => _disable(osName);
  TrackingOptions disableOsVersion() => _disable(osVersion);
  TrackingOptions disableDeviceBrand() => _disable(deviceBrand);
  TrackingOptions disableDeviceManufacturer() => _disable(deviceManufacturer);
  TrackingOptions disableDeviceModel() => _disable(deviceModel);
  TrackingOptions disableIpAddress() => _disable(ipAddress);
  TrackingOptions disableLanguage() => _disable(language);
  TrackingOptions disablePlatform() => _disable(platform);

  bool shouldTrack(String field) => !disabledFields.contains(field);
}

/// Configuration for the Flutter [Amplitude] client.
///
/// Defaults differ from the core: events, metadata and identity are persisted
/// (files on mobile/desktop, `shared_preferences` on the web), and session
/// tracking is on.
class Configuration extends core.Configuration {
  Configuration({
    required super.apiKey,
    super.flushQueueSize,
    super.flushIntervalMillis,
    super.instanceName,
    super.optOut,
    core.StorageProvider? storageProvider,
    core.LoggerProvider? loggerProvider,
    super.minIdLength,
    super.partnerId,
    super.callback,
    super.flushMaxRetries,
    super.useBatch,
    super.serverZone,
    super.serverUrl,
    super.plan,
    super.ingestionMetadata,
    super.identifyBatchIntervalMillis,
    core.StorageProvider? identifyInterceptStorageProvider,
    core.IdentityStorageProvider? identityStorageProvider,
    super.offline,
    super.deviceId,
    super.sessionId,
    super.httpClient,
    super.enableRequestBodyCompression,
    this.minTimeBetweenSessionsMillis = defaultMinTimeBetweenSessionsMillis,
    Set<AutocaptureOption> autocapture = const {AutocaptureOption.sessions},
    TrackingOptions? trackingOptions,
    this.flushEventsOnClose = true,
  })  : autocapture = {...autocapture},
        trackingOptions = trackingOptions ?? TrackingOptions(),
        super(
          storageProvider: storageProvider ?? defaultStorageProvider(),
          loggerProvider: loggerProvider ?? FlutterLoggerProvider(),
          identifyInterceptStorageProvider: identifyInterceptStorageProvider ?? defaultStorageProvider(),
          identityStorageProvider: identityStorageProvider ?? defaultIdentityStorageProvider(),
        );

  static const int defaultMinTimeBetweenSessionsMillis = 5 * 60 * 1000;

  /// A new session starts when the app returns to the foreground after this long.
  int minTimeBetweenSessionsMillis;

  /// Which events are tracked automatically.
  Set<AutocaptureOption> autocapture;

  TrackingOptions trackingOptions;

  /// Upload queued events when the app goes to the background.
  bool flushEventsOnClose;
}
