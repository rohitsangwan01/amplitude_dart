import '../amplitude.dart';
import '../events/base_event.dart';
import 'plugin.dart';

/// Ordered plugins of one [PluginType].
class Mediator {
  final List<Plugin> _plugins = [];

  void add(Plugin plugin) => _plugins.add(plugin);

  bool remove(Plugin plugin) {
    final before = _plugins.length;
    _plugins.removeWhere((p) => identical(p, plugin));
    return _plugins.length != before;
  }

  List<Plugin> snapshot() => List.of(_plugins);

  BaseEvent? execute(BaseEvent event) {
    BaseEvent? result = event;
    for (final plugin in snapshot()) {
      if (result == null) break;
      try {
        if (plugin is DestinationPlugin) {
          plugin.process(result);
        } else if (plugin is EventPlugin) {
          result = plugin.execute(result);
          result = switch (result) {
            null => null,
            IdentifyEvent() => plugin.identify(result),
            GroupIdentifyEvent() => plugin.groupIdentify(result),
            RevenueEvent() => plugin.revenue(result),
            _ => plugin.track(result),
          };
        } else {
          result = plugin.execute(result);
        }
      } catch (e, s) {
        // A throwing destination must not stop other destinations.
        if (plugin is! DestinationPlugin) rethrow;
        plugin.amplitude.logger.error('Destination ${plugin.runtimeType} failed: $e\n$s');
      }
    }
    return result;
  }
}

/// Runs events through plugins. Port of `com.amplitude.core.platform.Timeline`.
class Timeline {
  final Map<PluginType, Mediator> plugins = {for (final type in PluginType.values) type: Mediator()};
  final Map<String, Plugin> _reservedNames = {};
  late Amplitude amplitude;

  /// Runs [incomingEvent] through Before, Enrichment and Destination plugins.
  void process(BaseEvent incomingEvent) {
    // Opt out is checked here as events (e.g. session events) can enter the
    // timeline from places other than the public API.
    if (amplitude.optOut) return;
    final before = applyPlugins(PluginType.before, incomingEvent);
    final enriched = applyPlugins(PluginType.enrichment, before);
    applyPlugins(PluginType.destination, enriched);
  }

  Plugin? plugin(String name) => _reservedNames[name];

  void add(Plugin plugin) {
    final name = plugin.name;
    if (name != null) {
      if (_reservedNames.containsKey(name)) {
        amplitude.logger.warn('Plugin "$name" is already registered; keeping the existing one.');
        return;
      }
      _reservedNames[name] = plugin;
    }
    try {
      plugin.setup(amplitude);
      plugins[plugin.type]!.add(plugin);
    } catch (_) {
      if (name != null) _reservedNames.remove(name);
      rethrow;
    }
  }

  BaseEvent? applyPlugins(PluginType type, BaseEvent? event) => event == null ? null : plugins[type]!.execute(event);

  void remove(Plugin plugin) {
    final name = plugin.name;
    if (name != null && identical(_reservedNames[name], plugin)) _reservedNames.remove(name);
    for (final mediator in plugins.values) {
      if (mediator.remove(plugin)) plugin.teardown();
    }
  }

  List<Plugin> pluginsSnapshot() => [for (final m in plugins.values) ...m.snapshot()];

  T? findPlugin<T extends Plugin>() {
    for (final plugin in pluginsSnapshot()) {
      if (plugin is T) return plugin;
    }
    return null;
  }

  void applyClosure(void Function(Plugin plugin) closure) => pluginsSnapshot().forEach(closure);
}
