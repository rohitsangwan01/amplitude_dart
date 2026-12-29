import 'dart:convert';
import 'dart:io';

import '../storage/key_value_store.dart';
import '../utilities/serial_queue.dart';

/// [KeyValueStore] persisted as a JSON file. Writes are atomic (temp file + rename).
class FileKeyValueStore implements KeyValueStore {
  FileKeyValueStore(File file) : _resolveFile = (() async => file);

  /// Creates a store whose file is resolved on first use (e.g. via `path_provider`).
  FileKeyValueStore.lazy(Future<File> Function() resolveFile) : _resolveFile = resolveFile;

  final Future<File> Function() _resolveFile;
  File? _file;
  final SerialQueue _queue = SerialQueue();
  Map<String, String>? _values;

  Future<Map<String, String>> _load() async {
    if (_values != null) return _values!;
    final file = _file ??= await _resolveFile();
    try {
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        _values = (decoded as Map).map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {
      // A corrupt file is replaced on the next write.
    }
    return _values ??= {};
  }

  Future<void> _save(Map<String, String> values) async {
    final file = _file!;
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(values), flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<String?> getString(String key) => _queue.run(() async => (await _load())[key]);

  @override
  Future<void> setString(String key, String value) => _queue.run(() async {
        final values = await _load();
        if (values[key] == value) return;
        values[key] = value;
        await _save(values);
      });

  @override
  Future<void> remove(String key) => _queue.run(() async {
        final values = await _load();
        if (values.remove(key) != null) await _save(values);
      });
}
