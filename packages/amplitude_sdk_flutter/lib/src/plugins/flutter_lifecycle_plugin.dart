import 'dart:async';

import 'package:amplitude_dart/amplitude_dart.dart' as core;
import 'package:flutter/widgets.dart';

import '../amplitude.dart';
import '../configuration.dart';

/// Tracks foreground/background transitions and app lifecycle events.
/// Port of `AndroidLifecyclePlugin`, built on Flutter's [AppLifecycleListener].
///
/// The app is in the foreground while its lifecycle state is `resumed` or
/// `inactive`, and in the background while `hidden`, `paused` or `detached`.
class FlutterLifecyclePlugin extends core.Plugin {
  AppLifecycleListener? _listener;
  bool _inForeground = false;
  bool _wasInBackground = false;
  bool _trackedInstallOrUpdate = false;
  bool _persistedVersion = false;
  String? _previousVersion;
  String? _previousBuild;

  @override
  core.PluginType get type => core.PluginType.utility;

  @override
  String? get name => 'flutter-lifecycle';

  Amplitude get _amplitude => amplitude as Amplitude;
  Configuration get _configuration => amplitude.configuration as Configuration;
  bool get _trackLifecycles => _configuration.autocapture.contains(AutocaptureOption.appLifecycles);

  /// Reads the previously stored app version. Call before [setup].
  Future<void> loadPreviousVersion(core.Storage storage) async {
    _previousVersion = await storage.read(core.StorageKey.appVersion);
    _previousBuild = await storage.read(core.StorageKey.appBuild);
  }

  @override
  void setup(core.Amplitude amplitude) {
    super.setup(amplitude);
    final binding = WidgetsBinding.instance;
    _listener = AppLifecycleListener(binding: binding, onStateChange: _onStateChange);
    final state = binding.lifecycleState;
    // Before the first frame the state may be unknown; the app is starting in front.
    if (state == null || _isForegroundState(state)) {
      onAppForeground(DateTime.now().millisecondsSinceEpoch);
    }
  }

  @override
  void teardown() {
    _listener?.dispose();
    _listener = null;
  }

  static bool _isForegroundState(AppLifecycleState state) =>
      state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;

  void _onStateChange(AppLifecycleState state) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    if (_isForegroundState(state)) {
      if (!_inForeground) onAppForeground(timestamp);
    } else if (_inForeground) {
      onAppBackground(timestamp);
    }
  }

  @visibleForTesting
  void onAppForeground(int timestamp) {
    _amplitude.onEnterForeground(timestamp);
    _inForeground = true;
    _trackInstallOrUpdateIfNeeded();
    _persistVersionIfNeeded();
    if (_trackLifecycles) {
      final context = _amplitude.deviceContext;
      amplitude.track(core.EventTypes.applicationOpened, eventProperties: {
        core.EventProperties.fromBackground: _wasInBackground,
        core.EventProperties.version: context.versionName,
        core.EventProperties.build: context.buildNumber,
      });
    }
    _wasInBackground = false;
  }

  @visibleForTesting
  void onAppBackground(int timestamp) {
    _inForeground = false;
    // Tracked before exiting so it belongs to the departing session.
    if (_trackLifecycles) amplitude.track(core.EventTypes.applicationBackgrounded);
    _amplitude.onExitForeground(timestamp);
    _wasInBackground = true;
    if (_configuration.flushEventsOnClose) unawaited(amplitude.flush());
  }

  void _trackInstallOrUpdateIfNeeded() {
    if (_trackedInstallOrUpdate || !_trackLifecycles) return;
    _trackedInstallOrUpdate = true;
    final context = _amplitude.deviceContext;
    final version = context.versionName ?? 'Unknown';
    final build = context.buildNumber ?? 'Unknown';
    if (_previousBuild == null) {
      amplitude.track(core.EventTypes.applicationInstalled, eventProperties: {
        core.EventProperties.version: version,
        core.EventProperties.build: build,
      });
    } else if (build != _previousBuild) {
      amplitude.track(core.EventTypes.applicationUpdated, eventProperties: {
        core.EventProperties.previousVersion: _previousVersion,
        core.EventProperties.previousBuild: _previousBuild,
        core.EventProperties.version: version,
        core.EventProperties.build: build,
      });
    }
  }

  void _persistVersionIfNeeded() {
    if (_persistedVersion) return;
    _persistedVersion = true;
    final context = _amplitude.deviceContext;
    final storage = amplitude.storage;
    unawaited(() async {
      await storage.write(core.StorageKey.appVersion, context.versionName ?? 'Unknown');
      await storage.write(core.StorageKey.appBuild, context.buildNumber ?? 'Unknown');
    }());
  }
}
