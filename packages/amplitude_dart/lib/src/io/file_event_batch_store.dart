import 'dart:convert';
import 'dart:io';

import '../storage/event_batch_store.dart';

/// [EventBatchStore] using one file per batch. Port of Kotlin's `EventsFileManager`.
///
/// Files are named `<storageKey>-<index>`; the batch being written ends with
/// `.tmp`. Events are UTF-8 JSON objects separated by a NUL character. Split
/// batches get `-1` / `-2` suffixes.
class FileEventBatchStore implements EventBatchStore {
  FileEventBatchStore(this._directory, this.storageKey)
      : _pattern = RegExp('^${RegExp.escape(storageKey)}-([0-9]+)(?:-[0-9]+)*(\\.tmp)?\$');

  /// The directory may be resolved asynchronously (e.g. via `path_provider`).
  final Future<Directory> Function() _directory;
  final String storageKey;
  final RegExp _pattern;

  static const int maxFileSize = 975000;
  static const String delimiter = '\u0000';
  static const int _paddedLength = 10;

  Directory? _dir;
  File? _current;
  int? _nextIndex;

  Future<Directory> _resolve() async {
    if (_dir != null) return _dir!;
    final dir = await _directory();
    await dir.create(recursive: true);
    return _dir = dir;
  }

  Future<List<File>> _files() async {
    final dir = await _resolve();
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => _pattern.hasMatch(f.uri.pathSegments.last))
        .toList();
  }

  String _name(File f) => f.uri.pathSegments.last;

  Future<File> _currentFile() async {
    if (_current != null) return _current!;
    final files = await _files();
    final leftover = files.where((f) => _name(f).endsWith('.tmp')).toList();
    if (_nextIndex == null) {
      var max = -1;
      for (final f in files) {
        final index = int.parse(_pattern.firstMatch(_name(f))!.group(1)!);
        if (index > max) max = index;
      }
      _nextIndex = max + 1;
    }
    if (leftover.isNotEmpty) return _current = leftover.first;
    final dir = await _resolve();
    return _current = File('${dir.path}/$storageKey-${_nextIndex!}.tmp');
  }

  Future<void> _finish(File file) async {
    _current = null;
    _nextIndex = (_nextIndex ?? 0) + 1;
    if (!await file.exists() || !_name(file).endsWith('.tmp')) return;
    final finished = file.path.substring(0, file.path.length - 4);
    final target = await File(finished).exists()
        ? '$finished-${DateTime.now().millisecondsSinceEpoch}'
        : finished;
    await file.rename(target);
  }

  @override
  Future<void> append(String eventJson) async {
    var file = await _currentFile();
    if (await file.exists() && await file.length() > maxFileSize) {
      await _finish(file);
      file = await _currentFile();
    }
    await file.writeAsString('${eventJson.replaceAll(delimiter, '')}$delimiter', mode: FileMode.append, flush: true);
  }

  @override
  Future<void> rollover() async {
    final file = await _currentFile();
    if (await file.exists() && await file.length() > 0) await _finish(file);
  }

  @override
  Future<List<String>> list() async {
    final entries = <(String, String)>[];
    for (final file in await _files()) {
      final name = _name(file);
      if (name.endsWith('.tmp')) continue;
      final suffix = name.substring(storageKey.length + 1);
      final dash = suffix.indexOf('-');
      final key = dash >= 0
          ? suffix.substring(0, dash).padLeft(_paddedLength, '0') + suffix.substring(dash)
          : suffix.padLeft(_paddedLength, '0');
      entries.add((key, file.path));
    }
    entries.sort((a, b) => a.$1.compareTo(b.$1));
    return entries.map((e) => e.$2).toList();
  }

  @override
  Future<List<String>> read(String id) async {
    final file = File(id);
    if (!await file.exists()) return [];
    final content = await file.readAsString();
    if (!content.contains(delimiter)) return _legacy(content);
    return content.split(delimiter).where((e) => e.isNotEmpty).toList();
  }

  /// Older files stored a JSON array (or comma separated objects).
  List<String> _legacy(String content) {
    var trimmed = content.trim();
    while (trimmed.startsWith('[') || trimmed.startsWith(',')) {
      trimmed = trimmed.substring(1);
    }
    while (trimmed.endsWith(']') || trimmed.endsWith(',')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    try {
      return (jsonDecode('[$trimmed]') as List<Object?>).map(jsonEncode).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<bool> remove(String id) async {
    final file = File(id);
    if (!await file.exists()) return false;
    await file.delete();
    return true;
  }

  @override
  Future<void> split(String id, List<String> first, List<String> second) async {
    final original = File(id);
    if (!await original.exists()) return;
    Future<void> write(String path, List<String> events) async {
      final tmp = File('$path.tmp');
      await tmp.writeAsString(events.map((e) => '${e.replaceAll(delimiter, '')}$delimiter').join(), flush: true);
      await tmp.rename(path);
    }

    await write('$id-1', first);
    await write('$id-2', second);
    await original.delete();
  }
}
