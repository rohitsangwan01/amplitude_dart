# amplitude_sdk_flutter

> **Unofficial.** This is a community port. It is not made, endorsed or supported by Amplitude, Inc. For the official Flutter SDK, see [`amplitude_flutter`](https://pub.dev/packages/amplitude_flutter). "Amplitude" is a trademark of Amplitude, Inc.

Amplitude analytics for Flutter, written in Dart and ported from the Amplitude-Kotlin Android SDK.
It supports Android, iOS, macOS, Windows, Linux and web.

```dart
import 'package:amplitude_sdk_flutter/amplitude_sdk_flutter.dart';

final amplitude = Amplitude(Configuration(
  apiKey: 'API_KEY',
  autocapture: AutocaptureOption.all, // sessions, appLifecycles, screenViews
));

MaterialApp(navigatorObservers: [AmplitudeNavigatorObserver(amplitude)]);

amplitude.track('Song Played', eventProperties: {'title': 'Yellow'});
```

Use `await Amplitude.create(config)` to wait until the client is ready and the launch session is known.

## What it does

- **Sessions.** A session continues while the app is in the foreground. It also continues across a background
  gap shorter than `minTimeBetweenSessionsMillis` (default 5 minutes). Every event gets a `session_id` and an
  incrementing `event_id`, both persisted. `session_start` / `session_end` events are sent when
  `AutocaptureOption.sessions` is enabled.
- **App lifecycle** (`appLifecycles`): `[Amplitude] Application Installed`, `Updated`, `Opened` and
  `Backgrounded`. Uses `AppLifecycleListener` and `package_info_plus`.
- **Screen views** (`screenViews`): `AmplitudeNavigatorObserver` tracks `[Amplitude] Screen Viewed` using the
  route's name.
- **Device context.** `platform`, `os_name`, `os_version`, device brand/manufacturer/model, `version_name` and
  `language`, read with `device_info_plus`. Turn off individual fields with `TrackingOptions`.
- **Persistence.** Events, metadata and identity are stored as files in the app support directory, or in
  `shared_preferences` on the web. The device id survives restarts.
- **Flush on background**, unless `flushEventsOnClose: false`.

On macOS, sandboxed apps need the `com.apple.security.network.client` entitlement.

## Not ported (platform-specific)

- Element interaction, rage click and dead click autocapture.
- Deep links.
- ANR and crash reporting.
- Advertising ID, App Set ID and location.
- Connectivity detection.
- Legacy data migration.
