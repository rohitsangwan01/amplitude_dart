import 'dart:convert';

import 'event_batch_store.dart';
import 'key_value_store.dart';

/// [EventBatchStore] on top of a [KeyValueStore], used on the web.
///
/// Layout, for a store key `k`:
/// - `k.current`: JSON array of event strings being written.
/// - `k.batches`: JSON array of finished batch ids, oldest first.
/// - `k.batch.<id>`: JSON array of event strings.
/// - `k.index`: next batch number.
class KeyValueEventBatchStore implements EventBatchStore {
  KeyValueEventBatchStore(this.store, String storageKey, {this.maxBatchBytes = 500000})
      : _key = 'amplitude.events.$storageKey';

  final KeyValueStore store;
  final String _key;

  /// The current batch is finished once its contents reach this size.
  final int maxBatchBytes;

  List<String>? _current;
  int _currentBytes = 0;

  Future<List<String>> _loadCurrent() async {
    if (_current != null) return _current!;
    final raw = await store.getString('$_key.current');
    _current = raw == null ? [] : _decodeList(raw);
    _currentBytes = _current!.fold(0, (sum, e) => sum + e.length);
    return _current!;
  }

  static List<String> _decodeList(String raw) {
    try {
      return (jsonDecode(raw) as List<Object?>).cast<String>();
    } catch (_) {
      return [];
    }
  }

  Future<List<String>> _batchIds() async {
    final raw = await store.getString('$_key.batches');
    return raw == null ? [] : _decodeList(raw);
  }

  Future<void> _saveBatchIds(List<String> ids) => store.setString('$_key.batches', jsonEncode(ids));

  Future<String> _nextId() async {
    final index = int.tryParse(await store.getString('$_key.index') ?? '') ?? 0;
    await store.setString('$_key.index', '${index + 1}');
    return '$index';
  }

  Future<void> _addBatch(String id, List<String> events) async {
    await store.setString('$_key.batch.$id', jsonEncode(events));
    await _saveBatchIds([...await _batchIds(), id]);
  }

  @override
  Future<void> append(String eventJson) async {
    final current = await _loadCurrent();
    if (_currentBytes >= maxBatchBytes) await rollover();
    current.add(eventJson);
    _currentBytes += eventJson.length;
    await store.setString('$_key.current', jsonEncode(current));
  }

  @override
  Future<void> rollover() async {
    final current = await _loadCurrent();
    if (current.isEmpty) return;
    await _addBatch(await _nextId(), List.of(current));
    current.clear();
    _currentBytes = 0;
    await store.remove('$_key.current');
  }

  @override
  Future<List<String>> list() => _batchIds();

  @override
  Future<List<String>> read(String id) async {
    final raw = await store.getString('$_key.batch.$id');
    return raw == null ? [] : _decodeList(raw);
  }

  @override
  Future<bool> remove(String id) async {
    final ids = await _batchIds();
    final removed = ids.remove(id);
    await store.remove('$_key.batch.$id');
    await _saveBatchIds(ids);
    return removed;
  }

  @override
  Future<void> split(String id, List<String> first, List<String> second) async {
    final ids = await _batchIds();
    final position = ids.indexOf(id);
    if (position < 0) return;
    await store.remove('$_key.batch.$id');
    await store.setString('$_key.batch.$id-1', jsonEncode(first));
    await store.setString('$_key.batch.$id-2', jsonEncode(second));
    ids.replaceRange(position, position + 1, ['$id-1', '$id-2']);
    await _saveBatchIds(ids);
  }
}
