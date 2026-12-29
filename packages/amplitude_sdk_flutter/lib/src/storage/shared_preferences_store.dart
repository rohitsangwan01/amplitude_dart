import 'package:amplitude_dart/amplitude_dart.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [KeyValueStore] backed by `shared_preferences`.
class SharedPreferencesKeyValueStore implements KeyValueStore {
  SharedPreferencesKeyValueStore();

  Future<SharedPreferences>? _prefs;
  Future<SharedPreferences> get _instance => _prefs ??= SharedPreferences.getInstance();

  @override
  Future<String?> getString(String key) async => (await _instance).getString(key);

  @override
  Future<void> setString(String key, String value) async => (await _instance).setString(key, value);

  @override
  Future<void> remove(String key) async => (await _instance).remove(key);
}
