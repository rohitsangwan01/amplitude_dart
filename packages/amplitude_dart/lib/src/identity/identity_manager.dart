import 'dart:async';

import '../utilities/serial_queue.dart';
import 'identity_storage.dart';

/// Whether an identity change comes from loading storage or from an update.
enum IdentityUpdateType { initialized, updated }

/// Listens to identity changes on an [IdentityManager].
abstract class IdentityListener {
  void onUserIdChange(String? userId);
  void onDeviceIdChange(String? deviceId);
  void onIdentityChanged(Identity identity, IdentityUpdateType updateType);
}

/// Edits an identity; nothing changes until [commit].
abstract class IdentityEditor {
  IdentityEditor setUserId(String? userId);
  IdentityEditor setDeviceId(String? deviceId);
  void commit();
}

/// Durable identity persistence. Port of `com.amplitude.id.IdentityManager`.
///
/// In-memory updates are synchronous; writes to [IdentityStorage] happen in
/// the background, in order.
class IdentityManager {
  IdentityManager._(this._storage);

  /// Creates a manager and loads the persisted identity.
  static Future<IdentityManager> create(IdentityStorage storage) async {
    final manager = IdentityManager._(storage);
    manager.setIdentity(await storage.load(), updateType: IdentityUpdateType.initialized);
    return manager;
  }

  final IdentityStorage _storage;
  final SerialQueue _persistQueue = SerialQueue();
  final Set<IdentityListener> _listeners = {};
  Identity _identity = const Identity();
  bool _initialized = false;

  Identity getIdentity() => _identity;

  bool isInitialized() => _initialized;

  IdentityEditor editIdentity() => _Editor(this, _identity);

  void setIdentity(Identity identity, {IdentityUpdateType updateType = IdentityUpdateType.updated}) {
    final original = _identity;
    _identity = identity;
    if (updateType == IdentityUpdateType.initialized) _initialized = true;
    if (identity == original) return;
    final userIdChanged = identity.userId != original.userId;
    final deviceIdChanged = identity.deviceId != original.deviceId;
    if (updateType != IdentityUpdateType.initialized) {
      unawaited(_persistQueue.run(() async {
        if (userIdChanged) await _storage.saveUserId(identity.userId);
        if (deviceIdChanged) await _storage.saveDeviceId(identity.deviceId);
      }));
    }
    for (final listener in _listeners.toList()) {
      if (userIdChanged) listener.onUserIdChange(identity.userId);
      if (deviceIdChanged) listener.onDeviceIdChange(identity.deviceId);
      listener.onIdentityChanged(identity, updateType);
    }
  }

  /// Completes once every pending write has reached storage.
  Future<void> flush() => _persistQueue.run(() {});

  void addIdentityListener(IdentityListener listener) => _listeners.add(listener);

  void removeIdentityListener(IdentityListener listener) => _listeners.remove(listener);
}

class _Editor implements IdentityEditor {
  _Editor(this._manager, Identity original)
      : _userId = original.userId,
        _deviceId = original.deviceId;

  final IdentityManager _manager;
  String? _userId;
  String? _deviceId;

  @override
  IdentityEditor setUserId(String? userId) {
    _userId = userId;
    return this;
  }

  @override
  IdentityEditor setDeviceId(String? deviceId) {
    _deviceId = deviceId;
    return this;
  }

  @override
  void commit() => _manager.setIdentity(Identity(userId: _userId, deviceId: _deviceId));
}
