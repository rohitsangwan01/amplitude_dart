import 'dart:collection';

import '../events/identify.dart';
import 'identity_manager.dart';

/// The identity a plugin sees: ids plus the locally known user properties.
abstract class AnalyticsIdentity {
  String? get userId;
  String? get deviceId;
  Map<String, Object?> get userProperties;
}

/// An immutable [AnalyticsIdentity].
class IdentitySnapshot implements AnalyticsIdentity {
  IdentitySnapshot(this.userId, this.deviceId, Map<String, Object?> userProperties)
      : userProperties = _immutable(userProperties);

  @override
  final String? userId;
  @override
  final String? deviceId;
  @override
  final Map<String, Object?> userProperties;

  static Map<String, Object?> _immutable(Map<String, Object?> map) =>
      UnmodifiableMapView(map.map((k, v) => MapEntry(k, _immutableValue(v))));

  static Object? _immutableValue(Object? value) {
    if (value is Map) return _immutable(value.cast<String, Object?>());
    if (value is Iterable && value is! String) return List<Object?>.unmodifiable(value.map(_immutableValue));
    return value;
  }

  @override
  String toString() => 'IdentitySnapshot(userId: $userId, deviceId: $deviceId, userProperties: $userProperties)';
}

/// In-memory mirror of the current identity, read synchronously while enriching events.
class AmplitudeState {
  String? userId;
  String? deviceId;
  Map<String, Object?> userProperties = const {};
}

/// What an identity mutation changed.
class IdentityChange {
  IdentityChange(this.previous, this.current)
      : userIdChanged = previous.userId != current.userId,
        deviceIdChanged = previous.deviceId != current.deviceId,
        propertiesChanged = !_deepEquals(previous.userProperties, current.userProperties);

  final AnalyticsIdentity previous;
  final IdentitySnapshot current;
  final bool userIdChanged;
  final bool deviceIdChanged;
  final bool propertiesChanged;

  bool get idsChanged => userIdChanged || deviceIdChanged;
}

bool _deepEquals(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_deepEquals(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

class _Pending<T> {
  const _Pending(this.value);
  final T value;
}

final Set<String> _operationTypes = IdentifyOperation.values.map((e) => e.operationType).toSet();

/// Runtime owner of identity. Port of Kotlin's `IdentityCoordinator`.
///
/// Before [bootstrap] the persisted identity is unknown, so caller intent is
/// recorded as pending and wins over whatever storage holds.
class IdentityCoordinator {
  IdentityCoordinator(this.state);

  final AmplitudeState state;
  IdentityManager? _manager;
  _Pending<String?>? _pendingUserId;
  _Pending<String?>? _pendingDeviceId;

  IdentityManager? get identityManager => _manager;

  IdentitySnapshot snapshot() => IdentitySnapshot(state.userId, state.deviceId, state.userProperties);

  IdentityChange? setIdentity(AnalyticsIdentity identity) {
    final next = IdentitySnapshot(identity.userId, identity.deviceId, identity.userProperties);
    final previous = snapshot();
    if (_manager == null) {
      _pendingUserId = _Pending(next.userId);
      _pendingDeviceId = _Pending(next.deviceId);
    }
    final change = IdentityChange(previous, next);
    if (!change.idsChanged && !change.propertiesChanged) return null;
    state
      ..userId = next.userId
      ..deviceId = next.deviceId
      ..userProperties = next.userProperties;
    if (change.idsChanged) {
      _manager?.editIdentity().setUserId(next.userId).setDeviceId(next.deviceId).commit();
    }
    return change;
  }

  /// Applies `$clearAll`, `$unset` and `$set` (plus plain keys) to the local properties.
  bool applyUserProperties(Map<String, Object?> operations) {
    final updated = Map<String, Object?>.of(state.userProperties);
    if (operations.containsKey(IdentifyOperation.clearAll.operationType)) updated.clear();
    final unset = operations[IdentifyOperation.unset.operationType];
    if (unset is Map) unset.keys.forEach(updated.remove);
    final set = operations[IdentifyOperation.set.operationType];
    if (set is Map) {
      set.forEach((key, value) {
        if (key is String) updated[key] = value;
      });
    }
    operations.forEach((key, value) {
      if (!_operationTypes.contains(key)) updated[key] = value;
    });
    final changed = !_deepEquals(state.userProperties, updated);
    if (changed) state.userProperties = IdentitySnapshot(null, null, updated).userProperties;
    return changed;
  }

  IdentityChange? identify(String? userId, String? deviceId, Map<String, Object?>? operations) {
    final previous = snapshot();
    if (userId != null) state.userId = userId;
    if (deviceId != null) state.deviceId = deviceId;
    if (operations != null) applyUserProperties(operations);
    if (userId != null || deviceId != null) {
      final editor = _manager?.editIdentity();
      if (editor != null) {
        if (userId != null) editor.setUserId(userId);
        if (deviceId != null) editor.setDeviceId(deviceId);
        editor.commit();
      } else {
        if (userId != null) _pendingUserId = _Pending(userId);
        if (deviceId != null) _pendingDeviceId = _Pending(deviceId);
      }
    }
    final change = IdentityChange(previous, snapshot());
    return change.idsChanged || change.propertiesChanged ? change : null;
  }

  bool setUserId(String? userId) {
    final changed = state.userId != userId;
    state.userId = userId;
    final manager = _manager;
    if (manager != null) {
      manager.editIdentity().setUserId(userId).commit();
    } else {
      _pendingUserId = _Pending(userId);
    }
    return changed;
  }

  bool setDeviceId(String deviceId) {
    final changed = state.deviceId != deviceId;
    state.deviceId = deviceId;
    final manager = _manager;
    if (manager != null) {
      manager.editIdentity().setDeviceId(deviceId).commit();
    } else {
      _pendingDeviceId = _Pending(deviceId);
    }
    return changed;
  }

  IdentityChange reset(String newDeviceId) {
    final previous = snapshot();
    state
      ..userId = null
      ..deviceId = newDeviceId
      ..userProperties = const {};
    final manager = _manager;
    if (manager != null) {
      manager.editIdentity().setUserId(null).setDeviceId(newDeviceId).commit();
    } else {
      _pendingUserId = const _Pending(null);
      _pendingDeviceId = _Pending(newDeviceId);
    }
    return IdentityChange(previous, snapshot());
  }

  /// Connects persistence. Pending caller intent wins over the persisted identity.
  void bootstrap(IdentityManager manager) {
    _manager = manager;
    final persisted = manager.getIdentity();
    final userId = _pendingUserId != null ? _pendingUserId!.value : persisted.userId;
    final deviceId = _pendingDeviceId != null ? _pendingDeviceId!.value : persisted.deviceId;
    state
      ..userId = userId
      ..deviceId = deviceId;
    manager.editIdentity().setUserId(userId).setDeviceId(deviceId).commit();
    _pendingUserId = null;
    _pendingDeviceId = null;
  }
}
