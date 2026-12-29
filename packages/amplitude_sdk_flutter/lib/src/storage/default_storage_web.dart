import 'package:amplitude_dart/amplitude_dart.dart';

import 'shared_preferences_store.dart';

/// Web: events and metadata in `shared_preferences` (localStorage).
StorageProvider defaultStorageProvider() => KeyValueStorageProvider(SharedPreferencesKeyValueStore.new);

/// Web: identity in `shared_preferences` (localStorage).
IdentityStorageProvider defaultIdentityStorageProvider() =>
    KeyValueIdentityStorageProvider(SharedPreferencesKeyValueStore.new);
