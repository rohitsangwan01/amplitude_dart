import 'package:amplitude_dart/amplitude_dart.dart' as core;
import 'package:flutter/widgets.dart';

import 'configuration.dart';
import 'context/device_context.dart';
import 'plugins/flutter_context_plugin.dart';
import 'plugins/flutter_lifecycle_plugin.dart';
import 'session_timeline.dart';

/// Amplitude client for Flutter apps. Port of `com.amplitude.android.Amplitude`.
///
/// Adds sessions, app lifecycle tracking, device context and persistent
/// storage on top of the pure Dart core.
///
/// ```dart
/// final amplitude = Amplitude(Configuration(
///   apiKey: 'API_KEY',
///   autocapture: AutocaptureOption.all,
/// ));
/// amplitude.track('Song Played', eventProperties: {'title': 'Yellow'});
/// ```
class Amplitude extends core.Amplitude {
  Amplitude(Configuration configuration, {DeviceContextProvider? deviceContextProvider, super.state})
      : _deviceContextProvider = deviceContextProvider ?? const DefaultDeviceContextProvider(),
        super(_ensureBinding(configuration));

  /// Creates a client and waits until it is ready and the launch session is known.
  static Future<Amplitude> create(Configuration configuration, {DeviceContextProvider? deviceContextProvider}) async {
    final amplitude = Amplitude(configuration, deviceContextProvider: deviceContextProvider);
    await amplitude.isBuilt;
    await amplitude.sessionTimeline.drain();
    return amplitude;
  }

  static Configuration _ensureBinding(Configuration configuration) {
    WidgetsFlutterBinding.ensureInitialized();
    return configuration;
  }

  final DeviceContextProvider _deviceContextProvider;

  /// Device and app information, loaded while building.
  DeviceContext deviceContext = const DeviceContext();

  @override
  Configuration get configuration => super.configuration as Configuration;

  SessionTimeline get sessionTimeline => timeline as SessionTimeline;

  @override
  int get sessionId => sessionTimeline.sessionId;

  @override
  core.Timeline createTimeline() => SessionTimeline(initialSessionId: configuration.sessionId)..amplitude = this;

  @override
  Future<void> buildInternal() async {
    try {
      deviceContext = await _deviceContextProvider.load();
    } catch (e) {
      logger.warn('Failed to load device context: $e');
    }
    await sessionTimeline.start();
    final lifecycle = FlutterLifecyclePlugin();
    await lifecycle.loadPreviousVersion(storage);
    add(FlutterContextPlugin());
    add(core.GetAmpliExtrasPlugin());
    add(core.AmplitudeDestination());
    add(lifecycle);
  }

  /// Notifies plugins of a new session id.
  void notifySessionIdChanged(int sessionId) => notifyAllPlugins((p) => p.onSessionIdChanged(sessionId));

  /// Marks the app as foregrounded. Called by [FlutterLifecyclePlugin].
  void onEnterForeground(int timestamp) => sessionTimeline.onEnterForeground(timestamp);

  /// Marks the app as backgrounded. Called by [FlutterLifecyclePlugin].
  void onExitForeground(int timestamp) => sessionTimeline.onExitForeground(timestamp);

  @override
  Future<void> flush() async {
    await isBuilt;
    await sessionTimeline.drain();
    await super.flush();
  }

  @override
  Future<void> shutdown() async {
    await isBuilt;
    await sessionTimeline.drain();
    await super.shutdown();
  }
}
