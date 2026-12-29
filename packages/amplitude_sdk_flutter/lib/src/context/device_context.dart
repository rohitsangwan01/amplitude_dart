import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Device and app information attached to events.
class DeviceContext {
  const DeviceContext({
    this.platform,
    this.osName,
    this.osVersion,
    this.deviceBrand,
    this.deviceManufacturer,
    this.deviceModel,
    this.versionName,
    this.buildNumber,
    this.language,
  });

  final String? platform;
  final String? osName;
  final String? osVersion;
  final String? deviceBrand;
  final String? deviceManufacturer;
  final String? deviceModel;

  /// App version (e.g. `1.2.0`).
  final String? versionName;

  /// App build number (e.g. `42`).
  final String? buildNumber;
  final String? language;
}

/// Loads a [DeviceContext]. Replace it to customise or fake device information.
abstract class DeviceContextProvider {
  Future<DeviceContext> load();
}

/// Reads device information with `device_info_plus` and `package_info_plus`.
class DefaultDeviceContextProvider implements DeviceContextProvider {
  const DefaultDeviceContextProvider();

  @override
  Future<DeviceContext> load() async {
    String? versionName;
    String? buildNumber;
    try {
      final info = await PackageInfo.fromPlatform();
      versionName = info.version.isEmpty ? null : info.version;
      buildNumber = info.buildNumber.isEmpty ? null : info.buildNumber;
    } catch (_) {
      // Package info is optional.
    }
    final language = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final device = await _device();
    return DeviceContext(
      platform: device.platform,
      osName: device.osName,
      osVersion: device.osVersion,
      deviceBrand: device.deviceBrand,
      deviceManufacturer: device.deviceManufacturer,
      deviceModel: device.deviceModel,
      versionName: versionName,
      buildNumber: buildNumber,
      language: language,
    );
  }

  Future<DeviceContext> _device() async {
    final plugin = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final info = await plugin.webBrowserInfo;
        return DeviceContext(
          platform: 'Web',
          osName: info.browserName.name,
          osVersion: info.appVersion,
          deviceModel: info.platform,
          deviceManufacturer: info.vendor,
        );
      }
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final info = await plugin.androidInfo;
          return DeviceContext(
            platform: 'Android',
            osName: 'android',
            osVersion: info.version.release,
            deviceBrand: info.brand,
            deviceManufacturer: info.manufacturer,
            deviceModel: info.model,
          );
        case TargetPlatform.iOS:
          final info = await plugin.iosInfo;
          return DeviceContext(
            platform: 'iOS',
            osName: 'ios',
            osVersion: info.systemVersion,
            deviceBrand: 'Apple',
            deviceManufacturer: 'Apple',
            deviceModel: info.utsname.machine,
          );
        case TargetPlatform.macOS:
          final info = await plugin.macOsInfo;
          return DeviceContext(
            platform: 'macOS',
            osName: 'macos',
            osVersion: '${info.majorVersion}.${info.minorVersion}.${info.patchVersion}',
            deviceBrand: 'Apple',
            deviceManufacturer: 'Apple',
            deviceModel: info.model,
          );
        case TargetPlatform.windows:
          final info = await plugin.windowsInfo;
          return DeviceContext(
            platform: 'Windows',
            osName: 'windows',
            osVersion: '${info.majorVersion}.${info.minorVersion}.${info.buildNumber}',
            deviceModel: info.productName,
          );
        case TargetPlatform.linux:
          final info = await plugin.linuxInfo;
          return DeviceContext(
            platform: 'Linux',
            osName: info.id,
            osVersion: info.versionId,
            deviceModel: info.prettyName,
          );
        case TargetPlatform.fuchsia:
          return const DeviceContext(platform: 'Fuchsia', osName: 'fuchsia');
      }
    } catch (_) {
      return DeviceContext(platform: kIsWeb ? 'Web' : defaultTargetPlatform.name);
    }
  }
}
