# Porting status: Amplitude-Kotlin → Dart / Flutter

> **Unofficial.** This is a community port. It is not made, endorsed or supported by Amplitude, Inc. For the official Flutter SDK, see [`amplitude_flutter`](https://pub.dev/packages/amplitude_flutter). "Amplitude" is a trademark of Amplitude, Inc.

This file lists what has been ported from [`plans/Amplitude-Kotlin`](plans/Amplitude-Kotlin) and what has not.

- `core/…` paths mean `analytics-core/src/main/java/com/amplitude/core/…`.
- `android/…` paths mean `android/src/main/java/com/amplitude/android/…`.
- Dart paths are relative to `packages/amplitude_dart/lib/src/` (core) or
  `packages/amplitude_sdk_flutter/lib/src/` (flutter).

Legend: ✅ ported · 🟡 ported with changes · ❌ not ported

---

## 1. Core (`analytics-core` → `amplitude_dart`)

### Public API (`core/Amplitude.kt` → `amplitude.dart`)

| Feature | Status | Notes |
|---|---|---|
| `track(eventType, properties, options)` | ✅ | `track(eventType, eventProperties:, options:)` |
| `track(event, options, callback)` | 🟡 | Renamed `trackEvent(...)`: Dart has no overloads |
| `identify(Identify)` / `identify(Map)` | 🟡 | `identify(Identify)` / `identifyUserProperties(Map)` |
| `groupIdentify(...)` (Identify / Map) | 🟡 | `groupIdentify(...)` / `groupIdentifyProperties(...)` |
| `setGroup(type, name \| names[])` | ✅ | `groupName` is a `String` or `List<String>` |
| `revenue(Revenue)` / `revenue(RevenueEvent)` | 🟡 | `revenue(Revenue)` / `revenueEvent(RevenueEvent)` |
| `setUserId` / `getUserId` / `setDeviceId` / `getDeviceId` | ✅ | |
| `setIdentity(...)` | ✅ | Named params `userId`, `deviceId`, `userProperties` |
| `identity` (with local user properties) | ✅ | |
| `reset()` | ✅ | Clears user id and properties, rotates device id (`uuid + "R"`) |
| `optOut` (getter / setter, plugin notification) | ✅ | |
| `flush()` | 🟡 | Returns a `Future` that completes when the upload attempt finishes |
| `add` / `remove` / `findPlugin<T>()` / `plugin(name)` / `plugins<T>()` | ✅ | |
| `isBuilt` | 🟡 | `Future<void>`. Events tracked before build are buffered, then sent |
| `shutdown()` | 🟡 | New. Replaces Kotlin's JVM shutdown hook |
| `logEvent` / `logRevenue` (deprecated) | ❌ | Deprecated in Kotlin |
| `signalFlow` / `Signal` / `InterfaceSignal` | ❌ | Only used by Android autocapture and Session Replay |
| `analyticsClient` / `amplitudeContext` / `UniversalPlugin` / `AnalyticsClient` | ❌ | Merged into `Plugin`. Plugins get the `Amplitude` instance directly |
| `diagnostics` / `diagnosticsClient` | ❌ | See *Diagnostics* below |
| `remoteConfigClient` | ❌ | See *Remote config* below |
| `isAppInForeground` | ❌ | Only used by remote config |
| `Amplitude(apiKey) { ... }` builder DSL | ❌ | Use `Configuration(...)` named params |

### Configuration (`core/Configuration.kt`, `ConfigurationBuilder.kt` → `configuration.dart`)

| Option | Status |
|---|---|
| `apiKey`, `flushQueueSize`, `flushIntervalMillis`, `instanceName`, `optOut` | ✅ |
| `storageProvider`, `identifyInterceptStorageProvider`, `identityStorageProvider`, `loggerProvider` | ✅ |
| `minIdLength`, `partnerId`, `callback`, `useBatch`, `serverZone`, `serverUrl` | ✅ |
| `plan`, `ingestionMetadata`, `identifyBatchIntervalMillis` | ✅ |
| `offline`, `deviceId`, `sessionId`, `httpClient`, `enableRequestBodyCompression` | ✅ |
| `flushMaxRetries` | 🟡 Only used by in-memory storage, as in Kotlin (marked deprecated there) |
| `enableDiagnostics` | ❌ |
| `getApiHost()`, `shouldCompressUploadBody()`, `isValid()` | ✅ |
| `ConfigurationBuilder` | ❌ Replaced by named constructor params |

### Events (`core/events/*` → `events/`)

| Kotlin | Status | Notes |
|---|---|---|
| `BaseEvent`, `EventOptions` (all fields, `mergeEventOptions`, `isValid`, `attempts`) | ✅ | |
| `IdentifyEvent`, `GroupIdentifyEvent`, `RevenueEvent` | ✅ | |
| `Identify`: `set`, `setOnce`, `add`, `append`, `prepend`, `preInsert`, `postInsert`, `remove`, `unset`, `clearAll` | ✅ | One method per operation with an `Object` value, instead of ~100 typed overloads. Same conflict rules |
| `Revenue` (validation, receipt, `toRevenueEvent`) | ✅ | |
| `Plan`, `IngestionMetadata` | ✅ | |
| `AnalyticsEvent` interface | ❌ | Only needed for `UniversalPlugin` |

### Plugins and pipeline (`core/platform/*`, `core/platform/plugins/*`)

| Kotlin | Dart | Status | Notes |
|---|---|---|---|
| `Plugin` (types, `setup`, `execute`, `teardown`, `on*Changed`, `onReset`, `onIdentityChanged`) | `platform/plugin.dart` | ✅ | |
| `EventPlugin`, `DestinationPlugin` (nested timeline, `enabled`), `ObservePlugin` | `platform/plugin.dart` | ✅ | `EventPlugin.flush()` returns a `Future` |
| `Timeline`, `Mediator` (name dedup, opt-out check, isolated destinations) | `platform/timeline.dart` | ✅ | |
| `PluginHost` | `amplitude.dart` | ✅ | `plugin(name)`, `plugins<T>()` |
| `EventPipeline` | `platform/event_pipeline.dart` | 🟡 | Flushes by queue size and interval, `flushSizeDivider`, offline skip, 30s wait after 429, stop on invalid API key. **Change:** the retry wait is a timer rather than blocking the upload loop, and `flush()` calls during the wait are skipped |
| `ExponentialBackoffRetryHandler` | `utilities/exponential_backoff_retry_handler.dart` | ✅ | 1s / 8s / 32s / 128s, then 300s, with ±50% jitter |
| `AmplitudeDestination` | `plugins/amplitude_destination.dart` | ✅ | |
| `ContextPlugin` | `plugins/context_plugin.dart` | ✅ | |
| `GetAmpliExtrasPlugin` | `plugins/context_plugin.dart` | ✅ | |
| `IdentityEventSender` | — | ❌ | Depends on `EventBridge` |
| `IdentifyInterceptor` + in-memory / file handlers | `platform/identify_interceptor.dart` | ✅ | File handler generalised to work with any `BatchStorage` |
| `UniversalPlugin` | — | ❌ | Merged into `Plugin` |
| `network/NetworkTrackingPlugin`, `NetworkTrackingOptions` | — | ❌ | OkHttp-specific. Could become a `package:http` client wrapper later |

### Identity (`core/IdentityCoordinator.kt`, `State.kt`, `com/amplitude/id/*` → `identity/`)

| Kotlin | Status | Notes |
|---|---|---|
| `IdentityCoordinator` (pending intent before build, reset, applying local user properties) | ✅ | No locks needed (single isolate). Still commits before notifying plugins, so re-entrant calls behave the same |
| `State` | 🟡 | Renamed `AmplitudeState` (clashes with Flutter's `State`). Deprecated plugin registry dropped |
| `IdentitySnapshot`, `AnalyticsIdentity`, `IdentityChange` | ✅ | |
| `IdentityManager`, `IdentityListener`, `Identity`, `IdentityUpdateType` | ✅ | Persistence is async and runs in order |
| `IdentityStorage`, `IdentityStorageProvider`, `IdentityConfiguration` | 🟡 | Async. `IdentityConfiguration` slimmed to `instanceName` + `apiKey` |
| `IMIdentityStorage` | ✅ | `InMemoryIdentityStorageProvider` |
| `FileIdentityStorage` / `PropertiesFile` / `KeyValueStore` | 🟡 | `KeyValueIdentityStorage` on a generic `KeyValueStore`. File version in `io.dart` (JSON file, not `.properties`) |
| `IdentityContainer` (process-wide singleton shared with Experiment) | ❌ | One `IdentityManager` per `Amplitude` instance |

### Storage (`core/Storage.kt`, `core/utilities/*Storage*`, `EventsFileManager.kt` → `storage/`, `io/`)

| Kotlin | Status | Notes |
|---|---|---|
| `Storage`, `StorageProvider`, `Storage.Constants` | 🟡 | All methods async. Constants become `StorageKey` (remote-config keys dropped) |
| `InMemoryStorage` + `InMemoryResponseHandler` | ✅ | |
| `FileStorage` + `FileResponseHandler` | 🟡 | Generalised into `BatchStorage` + `BatchResponseHandler` on an `EventBatchStore`. Same 400 / 413-split / 429 / timeout / callback behaviour |
| `EventsFileManager` | 🟡 | `FileEventBatchStore` (`io.dart`): same NUL-delimited format, `.tmp` rollover, 975 KB cap, split naming, order, legacy JSON-array files. **Dropped:** v1 file migration |
| — | ✅ new | `KeyValueEventBatchStore`: event storage on any key/value store (used on web) |
| — | ✅ new | `FileKeyValueStore` (atomic JSON file) and `InMemoryKeyValueStore` |
| `UploadRequestStateStorage` | ❌ | Diagnostics only |

### HTTP (`core/utilities/http/*` → `http/`)

| Kotlin | Status | Notes |
|---|---|---|
| `HttpClientInterface` | 🟡 | Async `upload(events, diagnostics:)` |
| `HttpClient` | 🟡 | Uses `package:http` (VM and web). 20s timeout maps to 408, failures map to 500. Gzip on the VM only (none on web) |
| `AnalyticsRequest` (body, `client_upload_time`, `min_id_length`) | ✅ | |
| `AnalyticsResponse` hierarchy, `HttpStatus`, `ResponseHandler` | ✅ | |
| Generic `HttpClient.request()` (GET/PUT/…) | ❌ | Only used by remote config and diagnostics |

### Utilities and misc

| Kotlin | Status | Notes |
|---|---|---|
| `Constants` (+ `[Amplitude] …` event and property names) | ✅ | `Constants`, `EventTypes`, `EventProperties` |
| `JSONUtil`, `JSON.kt` (serialisation, truncation, deep copy) | ✅ | `utilities/json_util.dart` |
| `Logger`, `LoggerProvider`, `ConsoleLogger`, `ConsoleLoggerProvider` | ✅ | |
| `GzipUtils` | 🟡 | Via `dart:io` |
| `Hash`, `Sample`, `Time`, `KotlinUtils`, `LoggerExtensions` | ❌ | Not needed (used only by skipped features or covered by Dart's standard library) |
| `RestrictedAmplitudeFeature`, `AmplitudePreview` | ❌ | Kotlin opt-in annotations |
| — | ✅ new | `SerialQueue`: replaces coroutine dispatchers and mutexes |

### Not ported from core

| Area | Kotlin files | Reason |
|---|---|---|
| Diagnostics | `core/diagnostics/*`, `utilities/Diagnostics*.kt` | Internal SDK telemetry sent to Amplitude. `request_metadata` is not sent |
| Remote config | `core/remoteconfig/*` | Only drives Android autocapture and crash toggles, which aren't ported |
| Event bridge | `com/amplitude/eventbridge/*`, `AnalyticsEventReceiver`, `AnalyticsIdentityListener` | Bridge to the Experiment SDK |
| `common/ContextProvider` | `com/amplitude/common/*` | Replaced by Flutter `DeviceContextProvider` |

---

## 2. Android (`android` → `amplitude_sdk_flutter`)

### Ported

| Kotlin | Dart | Status | Notes |
|---|---|---|---|
| `Amplitude.kt` | `amplitude.dart` | 🟡 | `sessionId`, `onEnterForeground` / `onExitForeground`, `notifySessionIdChanged`, `create()` helper |
| `Configuration.kt` | `configuration.dart` | 🟡 | Adds `minTimeBetweenSessionsMillis`, `autocapture`, `trackingOptions`, `flushEventsOnClose`, and persistent default storage. Android-only options dropped (see below) |
| `Timeline.kt` (sessions) | `session_timeline.dart` | ✅ | Ordered message queue; restores `previous_session_id` / `last_event_id` / `last_event_time`; `session_start` / `session_end`; event ids; foreground rules |
| `AutocaptureOptions.kt` | `configuration.dart` | 🟡 | `sessions`, `appLifecycles`, `screenViews` only |
| `TrackingOptions.kt` | `configuration.dart` | 🟡 | version name, OS name/version, device brand/manufacturer/model, IP, language, platform |
| `plugins/AndroidLifecyclePlugin.kt` | `plugins/flutter_lifecycle_plugin.dart` | 🟡 | `AppLifecycleListener` instead of Activity/Process lifecycle. Installed / Updated / Opened (from background) / Backgrounded events, flush on background |
| `utilities/DefaultEventUtils.kt` (screen viewed) | `amplitude_navigator_observer.dart` | 🟡 | Flutter routes instead of Activities: `[Amplitude] Screen Viewed` from `route.settings.name` |
| `plugins/AndroidContextPlugin.kt` | `plugins/flutter_context_plugin.dart` | 🟡 | Device id from config, then persisted, then random. Context from `device_info_plus` / `package_info_plus` |
| `common/android/AndroidContextProvider.kt` | `context/device_context.dart` | 🟡 | Android, iOS, macOS, Windows, Linux, web. Swappable for tests |
| `utilities/AndroidLoggerProvider.kt`, `LogcatLogger.kt` | `flutter_logger.dart` | ✅ | `debugPrint` |
| `storage/*`, `utilities/AndroidStorage.kt`, `AndroidKVS.kt` | `storage/` | 🟡 | Files under the app support directory (io), `shared_preferences` on web |

### Not ported (platform-specific)

| Feature | Kotlin files | What it would need |
|---|---|---|
| Element interaction autocapture | `internal/gestures/*`, `internal/locators/*`, `ViewHierarchyScanner`, `ViewTarget*`, `compose/*` | Flutter gesture / semantics-tree capture |
| Frustration (rage / dead click) | `FrustrationInteractionsDetector`, `FrustrationAnalyticsUtils`, `InteractionsOptions` | Builds on element interactions |
| Deep links | `DefaultEventUtils.trackDeepLinkOpenedEvent` | `app_links` (or similar) package |
| Fragment views | `internal/fragments/*` | No Flutter equivalent |
| ANR detection | `anr/*` | Native code |
| Crash reporting | `crash/*` | `FlutterError.onError` / `PlatformDispatcher.onError` hook (possible later) |
| Legacy SDK migration | `migration/*`, `storage/LegacySdkStorageContext`, `AndroidStorageContextV1/V2` | Not needed for a new SDK |
| Advertising ID / App Set ID / Android ID | `useAdvertisingIdForDeviceId`, `useAppSetIdForDeviceId`, `newDeviceIdPerInstall` | Native plugins |
| Location | `locationListening` | `geolocator` (or similar) package |
| COPPA control | `enableCoppaControl` | Depends on ad ids / location above |
| Carrier, country | `AndroidContextProvider` | Native telephony / locale APIs |
| Network connectivity checker | `AndroidNetworkConnectivityChecker*`, `AndroidNetworkListener` | `connectivity_plus`. Setting `offline` manually works today |
| Network request tracking | `network/*` | `http` / `dio` client wrapper |
| Analytics connector (Experiment) | `plugins/AnalyticsConnector*` | Experiment SDK for Dart |
| Autocapture remote config | `AutocaptureManager`, `AutocaptureState`, `enableAutocaptureRemoteConfig` | Remote config client |
| Multi-instance registry | `AmplitudeRegistry`, `GuardedAmplitudeFeature` | — |
| Optional classpath plugins | `plugins/OptionalClasspathPlugins` | JVM-only |
| UI change signals | `signals/UiChangeSignal` | Session Replay |

---

## 3. Other Kotlin modules

| Module | Status |
|---|---|
| `streaming-analytics-android` | ❌ |
| `unified` | ❌ |
| `sdk-verification` | ❌ |
| `samples/` | 🟡 Replaced by `packages/amplitude_sdk_flutter/example` |

---

## 4. Behaviour differences to know about

1. **Async storage.** `Storage`, `IdentityStorage` and `KeyValueStore` are all async. Tracking calls stay synchronous and return immediately.
2. **Events before build are buffered** in the core, then sent once storage and identity are loaded. In Kotlin's JVM core they could be lost.
3. **Retry wait is non-blocking.** A failed upload starts a backoff timer. Uploads triggered during the wait, including `flush()`, are skipped until it fires.
4. **429 with file/key-value storage releases the whole batch** to be retried, as in Kotlin's `FileResponseHandler`. Only in-memory storage drops over-quota events individually.
5. **The core does not generate a device id**, as in Kotlin `analytics-core`. The Flutter layer does.
6. **Default log level** is `info` in the core and `warn` in Flutter.
7. **`Amplitude.create()`** (Flutter) waits until `sessionId` reflects the launch session.
8. **Library string** is `amplitude-dart/<version>` (core) and `amplitude-sdk-flutter/<version>` (Flutter).
9. **Web:** request bodies are not gzip-compressed. Events are stored in `shared_preferences` (localStorage), with batches rolling over at about 500 KB.
10. **400 drops events with too-short ids.** Indices listed in `events_with_invalid_id_lengths` are dropped and the rest resent, as Amplitude-TypeScript does. Kotlin ignores this field, so such a batch is retried forever. `setUserId` / `setDeviceId` also log a warning when the id is shorter than `minIdLength` (server default 5).

---

## 5. Tests

| Package | Tests | Covers |
|---|---|---|
| `amplitude_dart` | 50 (`dart test`) | Identify / Revenue / JSON, API facade, plugins, identity, flush triggers, retry / backoff, 400 (incl. short ids) / 413 / 429, identify batching, file storage |
| `amplitude_sdk_flutter` | 11 (`flutter test`) | Sessions, persistence across restarts, lifecycle events, screen views, device context, tracking options |
