import 'dart:async';

import 'package:meta/meta.dart';

import 'configuration.dart';
import 'constants.dart';
import 'events/base_event.dart';
import 'events/identify.dart';
import 'events/revenue.dart';
import 'identity/identity_manager.dart';
import 'identity/identity_storage.dart';
import 'identity/state.dart';
import 'logger.dart';
import 'platform/plugin.dart';
import 'platform/timeline.dart';
import 'plugins/amplitude_destination.dart';
import 'plugins/context_plugin.dart';
import 'storage/storage.dart';
import 'utilities/json_util.dart';

/// The Amplitude analytics client. Port of `com.amplitude.core.Amplitude`.
///
/// ```dart
/// final amplitude = Amplitude(Configuration(apiKey: 'API_KEY'));
/// amplitude
///   ..setUserId('user@example.com')
///   ..track('Button Clicked', eventProperties: {'color': 'red'});
/// await amplitude.flush();
/// ```
///
/// All tracking methods return immediately; storage and upload happen in the
/// background. Events tracked before [isBuilt] completes are buffered.
class Amplitude {
  Amplitude(this.configuration, {AmplitudeState? state}) : store = state ?? AmplitudeState() {
    if (!configuration.isValid()) throw ArgumentError('invalid configuration');
    identityCoordinator = IdentityCoordinator(store);
    timeline = createTimeline();
    final completer = Completer<void>();
    isBuilt = completer.future;
    // Build on a microtask so subclass constructors finish first.
    scheduleMicrotask(() async {
      try {
        await build();
        _built = true;
        final pending = List.of(_pendingEvents);
        _pendingEvents.clear();
        pending.forEach(timeline.process);
        completer.complete();
      } catch (e, s) {
        logger.error('Failed to build Amplitude: $e\n$s');
        completer.completeError(e, s);
      }
    });
    // Avoid an unhandled error if nobody awaits isBuilt.
    isBuilt.ignore();
  }

  final Configuration configuration;
  final AmplitudeState store;

  @protected
  late final IdentityCoordinator identityCoordinator;
  late final Timeline timeline;

  /// Completes once storage and identity are loaded and default plugins are added.
  late final Future<void> isBuilt;
  bool _built = false;
  final List<BaseEvent> _pendingEvents = [];

  late final Logger logger = configuration.loggerProvider.getLogger(configuration.instanceName);
  late final Storage storage = configuration.storageProvider.getStorage(this);
  late Storage identifyInterceptStorage;
  late IdentityStorage identityStorage;
  late IdentityManager identityManager;

  /// The current identity: user id, device id and locally known user properties.
  AnalyticsIdentity get identity => identityCoordinator.snapshot();

  /// The current session id, or -1 when this SDK does not track sessions.
  int get sessionId => -1;

  bool get optOut => configuration.optOut;
  set optOut(bool value) {
    configuration.optOut = value;
    _notifyPlugins((p) => p.onOptOutChanged(value));
  }

  /// Creates the event timeline. Override to customise event processing.
  @protected
  Timeline createTimeline() => Timeline()..amplitude = this;

  @protected
  IdentityConfiguration createIdentityConfiguration() =>
      IdentityConfiguration(instanceName: configuration.instanceName, apiKey: configuration.apiKey);

  /// Loads storage and identity and adds default plugins.
  @protected
  @mustCallSuper
  Future<void> build() async {
    identifyInterceptStorage =
        configuration.identifyInterceptStorageProvider.getStorage(this, prefix: 'amplitude-identify-intercept');
    identityStorage = configuration.identityStorageProvider.getIdentityStorage(createIdentityConfiguration());
    identityManager = await IdentityManager.create(identityStorage);
    identityCoordinator.bootstrap(identityManager);
    await buildInternal();
  }

  /// Adds the default plugins. Override to replace them.
  @protected
  Future<void> buildInternal() async {
    add(ContextPlugin());
    add(GetAmpliExtrasPlugin());
    add(AmplitudeDestination());
  }

  /// Tracks [event].
  Amplitude trackEvent(BaseEvent event, {EventOptions? options, EventCallback? callback}) {
    if (options != null) event.mergeEventOptions(options);
    if (callback != null) event.callback = callback;
    _process(event);
    return this;
  }

  /// Tracks an event called [eventType].
  Amplitude track(String eventType, {Map<String, Object?>? eventProperties, EventOptions? options}) {
    final event = BaseEvent(eventType: eventType, eventProperties: eventProperties == null ? null : {...eventProperties});
    if (options != null) event.mergeEventOptions(options);
    _process(event);
    return this;
  }

  /// Sends user property operations.
  Amplitude identify(Identify identify, {EventOptions? options}) {
    final event = IdentifyEvent()..userProperties = identify.properties;
    if (options != null) event.mergeEventOptions(options);
    // Option ids and the properties form one identity change.
    _process(event, optionUserId: options?.userId, optionDeviceId: options?.deviceId);
    return this;
  }

  /// Sets user properties (`$set` for each non-null value).
  Amplitude identifyUserProperties(Map<String, Object?> userProperties, {EventOptions? options}) =>
      identify(_toIdentify(userProperties), options: options);

  Amplitude setUserId(String? userId) {
    _warnIfIdTooShort('user id', userId);
    if (!identityCoordinator.setUserId(userId)) return this;
    final plugins = _pluginsSnapshot();
    for (final p in plugins) {
      _safelyNotify(p, (p) => p.onUserIdChanged(store.userId));
    }
    _notifyIdentityChanged(plugins);
    return this;
  }

  String? getUserId() => store.userId;

  Amplitude setDeviceId(String deviceId) {
    _warnIfIdTooShort('device id', deviceId);
    if (!identityCoordinator.setDeviceId(deviceId)) return this;
    final plugins = _pluginsSnapshot();
    for (final p in plugins) {
      _safelyNotify(p, (p) => p.onDeviceIdChanged(store.deviceId));
    }
    _notifyIdentityChanged(plugins);
    return this;
  }

  String? getDeviceId() => store.deviceId;

  /// Amplitude rejects ids shorter than `min_id_length` (default 5) with HTTP 400.
  void _warnIfIdTooShort(String kind, String? id) {
    final min = configuration.minIdLength ?? Constants.defaultMinIdLength;
    if (id != null && id.length < min) {
      logger.warn('The $kind "$id" is shorter than $min characters. Amplitude will reject events '
          'with it. Use a longer id or set Configuration.minIdLength.');
    }
  }

  /// Replaces the whole identity at once. New user properties are uploaded with `$set`.
  Amplitude setIdentity({String? userId, String? deviceId, Map<String, Object?> userProperties = const {}}) {
    final change = identityCoordinator.setIdentity(IdentitySnapshot(userId, deviceId, userProperties));
    if (change == null) return this;
    final snapshot = change.current;
    final plugins = _pluginsSnapshot();
    if (change.propertiesChanged && snapshot.userProperties.isNotEmpty) {
      final event = IdentifyEvent()
        ..userId = snapshot.userId
        ..deviceId = snapshot.deviceId
        ..userProperties = {IdentifyOperation.set.operationType: snapshot.userProperties};
      if (_prepare(event)) _queuePrepared(event);
    }
    _notifyIdsChanged(change, plugins);
    _notifyIdentityChanged(plugins);
    return this;
  }

  /// Clears the user id and properties and generates a new device id.
  Amplitude reset() {
    resetWithDeviceId(ContextPlugin.generateRandomDeviceId());
    return this;
  }

  @protected
  void resetWithDeviceId(String newDeviceId) {
    final change = identityCoordinator.reset(newDeviceId);
    final plugins = _pluginsSnapshot();
    if (change.userIdChanged) {
      for (final p in plugins) {
        _safelyNotify(p, (p) => p.onUserIdChanged(store.userId));
      }
    }
    for (final p in plugins) {
      _safelyNotify(p, (p) => p.onDeviceIdChanged(store.deviceId));
    }
    _notifyIdentityChanged(plugins);
    for (final p in plugins) {
      _safelyNotify(p, (p) => p.onReset());
    }
  }

  /// Sends group property operations.
  Amplitude groupIdentify(String groupType, String groupName, Identify identify, {EventOptions? options}) {
    final event = GroupIdentifyEvent()
      ..groups = {groupType: groupName}
      ..groupProperties = identify.properties;
    if (options != null) event.mergeEventOptions(options);
    _process(event);
    return this;
  }

  /// Sets group properties (`$set` for each non-null value).
  Amplitude groupIdentifyProperties(String groupType, String groupName, Map<String, Object?> groupProperties,
          {EventOptions? options}) =>
      groupIdentify(groupType, groupName, _toIdentify(groupProperties), options: options);

  /// Adds the user to a group. [groupName] is a `String` or a `List<String>`.
  Amplitude setGroup(String groupType, Object groupName, {EventOptions? options}) {
    assert(groupName is String || groupName is List<String>);
    final event = IdentifyEvent()
      ..groups = {groupType: groupName}
      ..userProperties = (Identify()..set(groupType, groupName)).properties;
    return trackEvent(event, options: options);
  }

  /// Tracks a revenue event. Invalid revenue (no price) is ignored.
  Amplitude revenue(Revenue revenue, {EventOptions? options}) {
    if (!revenue.isValid()) {
      logger.warn('Invalid revenue object, missing required fields');
      return this;
    }
    final event = revenue.toRevenueEvent();
    if (options != null) event.mergeEventOptions(options);
    _process(event);
    return this;
  }

  Amplitude revenueEvent(RevenueEvent event) {
    _process(event);
    return this;
  }

  Amplitude add(Plugin plugin) {
    timeline.add(plugin);
    return this;
  }

  Amplitude remove(Plugin plugin) {
    timeline.remove(plugin);
    return this;
  }

  T? findPlugin<T extends Plugin>() => timeline.findPlugin<T>();

  Plugin? plugin(String name) => timeline.plugin(name);

  List<T> plugins<T extends Plugin>() => _pluginsSnapshot().whereType<T>().toList();

  /// Uploads all queued events. Completes when the upload attempt finishes.
  Future<void> flush() async {
    await isBuilt;
    await Future.wait(_pluginsSnapshot().whereType<EventPlugin>().map((p) => p.flush()));
  }

  /// Removes all plugins (stopping uploads). The instance cannot be used afterwards.
  @mustCallSuper
  Future<void> shutdown() async {
    await isBuilt;
    for (final p in _pluginsSnapshot()) {
      timeline.remove(p);
    }
    await identityManager.flush();
  }

  void _process(BaseEvent event, {String? optionUserId, String? optionDeviceId}) {
    final accepted = _prepare(event);
    final operations = accepted && event.eventType == Constants.identifyEvent ? event.userProperties : null;
    final change = (optionUserId != null || optionDeviceId != null || operations != null)
        ? identityCoordinator.identify(optionUserId, optionDeviceId, operations)
        : null;
    if (change != null) _notifyIdsChanged(change, _pluginsSnapshot());
    try {
      if (accepted) _queuePrepared(event);
    } finally {
      if (change != null) _notifyIdentityChanged(_pluginsSnapshot());
    }
  }

  void _queuePrepared(BaseEvent event) {
    logger.debug('Logged event with type: ${event.eventType}');
    if (_built) {
      timeline.process(event);
    } else {
      _pendingEvents.add(event);
    }
  }

  bool _prepare(BaseEvent event) {
    if (optOut) {
      logger.info('Skip event for opt out config.');
      return false;
    }
    if (event.eventType.trim().isEmpty) {
      logger.warn('Event has an empty event type, dropping it.');
      return false;
    }
    event.timestamp ??= DateTime.now().millisecondsSinceEpoch;
    // Sever references to caller-owned maps.
    if (event.eventProperties != null) event.eventProperties = deepCopyMap(event.eventProperties!);
    if (event.userProperties != null) event.userProperties = deepCopyMap(event.userProperties!);
    if (event.groups != null) event.groups = deepCopyMap(event.groups!);
    if (event.groupProperties != null) event.groupProperties = deepCopyMap(event.groupProperties!);
    return true;
  }

  List<Plugin> _pluginsSnapshot() => timeline.pluginsSnapshot();

  /// Calls [block] on every plugin, isolating failures.
  @protected
  void notifyAllPlugins(void Function(Plugin plugin) block) => _notifyPlugins(block);

  void _notifyPlugins(void Function(Plugin plugin) block) {
    for (final p in _pluginsSnapshot()) {
      _safelyNotify(p, block);
    }
  }

  void _notifyIdsChanged(IdentityChange change, List<Plugin> plugins) {
    if (change.userIdChanged) {
      for (final p in plugins) {
        _safelyNotify(p, (p) => p.onUserIdChanged(store.userId));
      }
    }
    if (change.deviceIdChanged) {
      for (final p in plugins) {
        _safelyNotify(p, (p) => p.onDeviceIdChanged(store.deviceId));
      }
    }
  }

  void _notifyIdentityChanged([List<Plugin>? plugins]) {
    for (final p in plugins ?? _pluginsSnapshot()) {
      _safelyNotify(p, (p) => p.onIdentityChanged(identity));
    }
  }

  void _safelyNotify(Plugin plugin, void Function(Plugin plugin) block) {
    try {
      block(plugin);
    } catch (e) {
      logger.warn("Plugin '${plugin.name ?? plugin.runtimeType}' threw during state callback: $e");
    }
  }

  Identify _toIdentify(Map<String, Object?> properties) {
    final identify = Identify();
    properties.forEach((key, value) {
      if (value != null) identify.set(key, value);
    });
    return identify;
  }
}
