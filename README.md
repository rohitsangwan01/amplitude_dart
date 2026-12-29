# Amplitude Dart

> **Unofficial.** This is a community port. It is not made, endorsed or supported by Amplitude, Inc. For the official Flutter SDK, see [`amplitude_flutter`](https://pub.dev/packages/amplitude_flutter). "Amplitude" is a trademark of Amplitude, Inc.

An Amplitude analytics SDK written in Dart for Flutter and pure-Dart apps. It is ported from
[Amplitude-Kotlin](plans/Amplitude-Kotlin) and has no native code of its own.

| Package | What it is | Kotlin equivalent |
|---|---|---|
| [`packages/amplitude_dart`](packages/amplitude_dart) | Pure Dart core. Runs on the Dart VM (server, CLI) and the web. | `analytics-core` |
| [`packages/amplitude_sdk_flutter`](packages/amplitude_sdk_flutter) | Flutter layer: sessions, app lifecycle, screen views, device context, persistent storage. | `android` |
| [`packages/amplitude_sdk_flutter/example`](packages/amplitude_sdk_flutter/example) | Demo app | `samples/` |

The repo is a [pub workspace](https://dart.dev/tools/pub/workspaces):

```bash
flutter pub get                                     # once, at the root
(cd packages/amplitude_dart && dart test)           # core tests
(cd packages/amplitude_sdk_flutter && flutter test)
(cd packages/amplitude_sdk_flutter/example && flutter run --dart-define=AMPLITUDE_API_KEY=<key>)
```

## Ported vs. skipped

See **[PORTING.md](PORTING.md)** for the full file-by-file status of what is and isn't ported, and the behaviour differences.

Ported:
- Events, `Identify`, `Revenue`, groups.
- Plugin timeline (Before → Enrichment → Destination, plus Utility and Observe).
- Event pipeline: flush by queue size and by interval, backoff retries, 400/413/429 handling, event callbacks.
- Identify batching.
- Identity persistence, opt out, offline mode.
- File and key/value storage.
- Sessions, app lifecycle events, screen views (via `NavigatorObserver`), device context and tracking options.

Skipped for now, because they are platform-specific or out of scope:
- Element interaction and frustration autocapture.
- Deep links.
- ANR and crash reporting.
- Legacy storage migration.
- Advertising ID, App Set ID and location.
- Network connectivity detection.
- Network request tracking.
- Experiment / analytics connector and event bridge.
- Remote config and SDK diagnostics.
- Session Replay and streaming.


