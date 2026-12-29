import 'dart:async';

import '../amplitude.dart';
import '../events/base_event.dart';
import '../identity/state.dart';
import 'timeline.dart';

/// Where a plugin runs in the event pipeline.
///
/// Events flow Before → Enrichment → Destination. Utility and Observe plugins
/// are not in the event path; they only receive callbacks.
enum PluginType { before, enrichment, destination, utility, observe }

/// Extends or observes an Amplitude instance. Port of `com.amplitude.core.platform.Plugin`.
///
/// ```dart
/// class AddPlatformPlugin extends Plugin {
///   @override
///   PluginType get type => PluginType.enrichment;
///
///   @override
///   BaseEvent? execute(BaseEvent event) {
///     event.eventProperties = {...?event.eventProperties, 'source': 'cli'};
///     return event;
///   }
/// }
/// amplitude.add(AddPlatformPlugin());
/// ```
abstract class Plugin {
  PluginType get type;

  /// Optional stable id. Registering another plugin with the same name is ignored.
  String? get name => null;

  late Amplitude amplitude;

  /// Called when the plugin is added. Call `super.setup(amplitude)` when overriding.
  void setup(Amplitude amplitude) => this.amplitude = amplitude;

  /// Transforms an event. Return `null` to drop it.
  BaseEvent? execute(BaseEvent event) => event;

  /// Called when the plugin is removed.
  void teardown() {}

  /// Called when the user id changes. Not called when set to the same value.
  void onUserIdChanged(String? userId) {}

  /// Called when the device id changes, or on reset.
  void onDeviceIdChanged(String? deviceId) {}

  /// Called after any identity change (ids or locally known user properties).
  void onIdentityChanged(AnalyticsIdentity identity) {}

  /// Called when the session id changes. Only fires on SDKs that track sessions.
  void onSessionIdChanged(int sessionId) {}

  /// Called when opt out changes.
  void onOptOutChanged(bool optOut) {}

  /// Called on `reset()`, after its identity callbacks.
  void onReset() {}
}

/// A plugin with per-event-type hooks.
abstract class EventPlugin extends Plugin {
  BaseEvent? track(BaseEvent payload) => payload;
  IdentifyEvent? identify(IdentifyEvent payload) => payload;
  GroupIdentifyEvent? groupIdentify(GroupIdentifyEvent payload) => payload;
  RevenueEvent? revenue(RevenueEvent payload) => payload;

  /// Uploads anything buffered.
  Future<void> flush() async {}
}

/// Sends events somewhere. Each destination has its own Before/Enrichment
/// plugins that only apply to it.
abstract class DestinationPlugin extends EventPlugin {
  final Timeline _timeline = Timeline();

  /// When `false`, the destination skips every event.
  bool enabled = true;

  @override
  PluginType get type => PluginType.destination;

  @override
  void setup(Amplitude amplitude) {
    super.setup(amplitude);
    _timeline.amplitude = amplitude;
  }

  /// Adds a plugin that only runs for this destination.
  void add(Plugin plugin) => _timeline.add(plugin);

  void remove(Plugin plugin) => _timeline.remove(plugin);

  BaseEvent? process(BaseEvent? event) {
    if (!enabled) return null;
    final before = _timeline.applyPlugins(PluginType.before, event);
    final enriched = _timeline.applyPlugins(PluginType.enrichment, before);
    if (enriched == null) return null;
    return switch (enriched) {
      IdentifyEvent() => identify(enriched),
      GroupIdentifyEvent() => groupIdentify(enriched),
      RevenueEvent() => revenue(enriched),
      _ => track(enriched),
    };
  }

  @override
  BaseEvent? execute(BaseEvent event) => null;
}

/// A plugin that only observes state changes.
abstract class ObservePlugin extends Plugin {
  @override
  PluginType get type => PluginType.observe;

  @override
  BaseEvent? execute(BaseEvent event) => null;
}
