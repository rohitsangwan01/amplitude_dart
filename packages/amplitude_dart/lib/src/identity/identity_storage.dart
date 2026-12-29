import '../storage/key_value_store.dart';

/// A persisted user id / device id pair.
class Identity {
  const Identity({this.userId, this.deviceId});
  final String? userId;
  final String? deviceId;

  @override
  bool operator ==(Object other) => other is Identity && other.userId == userId && other.deviceId == deviceId;

  @override
  int get hashCode => Object.hash(userId, deviceId);

  @override
  String toString() => 'Identity(userId: $userId, deviceId: $deviceId)';
}

/// Settings used to create an [IdentityStorage].
class IdentityConfiguration {
  const IdentityConfiguration({required this.instanceName, required this.apiKey});
  final String instanceName;
  final String apiKey;
}

/// Persists the identity of an Amplitude instance.
abstract class IdentityStorage {
  Future<Identity> load();
  Future<void> saveUserId(String? userId);
  Future<void> saveDeviceId(String? deviceId);
  Future<void> delete();
}

/// Creates an [IdentityStorage].
abstract class IdentityStorageProvider {
  IdentityStorage getIdentityStorage(IdentityConfiguration configuration);
}

/// [IdentityStorage] on a [KeyValueStore].
class KeyValueIdentityStorage implements IdentityStorage {
  KeyValueIdentityStorage(this.store, String instanceName) : _prefix = 'amplitude.identity.$instanceName';

  final KeyValueStore store;
  final String _prefix;

  String get _userIdKey => '$_prefix.user_id';
  String get _deviceIdKey => '$_prefix.device_id';

  @override
  Future<Identity> load() async =>
      Identity(userId: await store.getString(_userIdKey), deviceId: await store.getString(_deviceIdKey));

  Future<void> _save(String key, String? value) => value == null ? store.remove(key) : store.setString(key, value);

  @override
  Future<void> saveUserId(String? userId) => _save(_userIdKey, userId);

  @override
  Future<void> saveDeviceId(String? deviceId) => _save(_deviceIdKey, deviceId);

  @override
  Future<void> delete() async {
    await store.remove(_userIdKey);
    await store.remove(_deviceIdKey);
  }
}

/// Keeps identity in memory only.
class InMemoryIdentityStorageProvider implements IdentityStorageProvider {
  const InMemoryIdentityStorageProvider();

  @override
  IdentityStorage getIdentityStorage(IdentityConfiguration configuration) =>
      KeyValueIdentityStorage(InMemoryKeyValueStore(), configuration.instanceName);
}

/// Persists identity in a [KeyValueStore].
class KeyValueIdentityStorageProvider implements IdentityStorageProvider {
  KeyValueIdentityStorageProvider(this.keyValueStoreFactory);
  final KeyValueStore Function() keyValueStoreFactory;

  @override
  IdentityStorage getIdentityStorage(IdentityConfiguration configuration) =>
      KeyValueIdentityStorage(keyValueStoreFactory(), configuration.instanceName);
}
