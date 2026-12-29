# amplitude_dart

> **Unofficial.** This is a community port. It is not made, endorsed or supported by Amplitude, Inc. For the official Flutter SDK, see [`amplitude_flutter`](https://pub.dev/packages/amplitude_flutter). "Amplitude" is a trademark of Amplitude, Inc.

The pure Dart core of the Amplitude analytics SDK, ported from Amplitude-Kotlin's `analytics-core`.
It runs on the Dart VM and the web. For Flutter apps, use `amplitude_sdk_flutter`, which builds on this package.

```dart
import 'package:amplitude_dart/amplitude_dart.dart';

final amplitude = Amplitude(Configuration(apiKey: 'API_KEY', deviceId: 'my-device'));

amplitude
  ..setUserId('user@example.com')
  ..track('Button Clicked', eventProperties: {'color': 'red'})
  ..identify(Identify()..set('plan', 'pro')..add('logins', 1))
  ..revenue(Revenue()..productId = 'sku'..price = 3.99);

await amplitude.flush();
```

The core does not generate a device id: pass `deviceId` or call `setUserId`. Events with neither are dropped,
as in the Kotlin core.

## Storage

The default is in-memory. On the VM, persist to disk with `package:amplitude_dart/io.dart`:

```dart
import 'dart:io';
import 'package:amplitude_dart/io.dart';

final dir = Directory('.amplitude');
Configuration(
  apiKey: 'API_KEY',
  storageProvider: FileStorageProvider.directory(dir),
  identifyInterceptStorageProvider: FileStorageProvider.directory(dir),
  identityStorageProvider: FileIdentityStorageProvider.directory(dir),
);
```

To store data anywhere else, implement `KeyValueStore` and use `KeyValueStorageProvider` /
`KeyValueIdentityStorageProvider`.

## Plugins

```dart
class AppInfoPlugin extends Plugin {
  @override
  PluginType get type => PluginType.enrichment;

  @override
  BaseEvent? execute(BaseEvent event) {
    event.appVersion = '1.2.3';
    return event; // return null to drop the event
  }
}

amplitude.add(AppInfoPlugin());
```

Plugin types run in this order: `before` → `enrichment` → `destination`. `utility` and `observe` plugins only
receive callbacks such as `onUserIdChanged`, `onDeviceIdChanged`, `onIdentityChanged`, `onSessionIdChanged`,
`onOptOutChanged` and `onReset`.

## Differences from Kotlin

- Methods whose Kotlin versions are overloads have distinct names here:
  - `track` / `trackEvent`
  - `identify` / `identifyUserProperties`
  - `groupIdentify` / `groupIdentifyProperties`
  - `revenue` / `revenueEvent`
- `Storage`, `IdentityStorage` and `flush()` are asynchronous.
- `ConfigurationBuilder` is replaced by named constructor parameters.
- Kotlin's `State` is called `AmplitudeState`, to avoid clashing with Flutter's `State`.
- Not ported: `EventBridge`, remote config, diagnostics, and the deprecated APIs.
