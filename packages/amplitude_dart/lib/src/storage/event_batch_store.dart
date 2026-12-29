/// Persists events as batches. Generalises Kotlin's `EventsFileManager` so the
/// same [BatchStorage] logic runs on files (VM) and key/value stores (web).
///
/// Events are appended to a "current" batch. [rollover] finishes it, making it
/// visible to [list].
abstract class EventBatchStore {
  Future<void> append(String eventJson);
  Future<void> rollover();

  /// Ids of finished batches, oldest first.
  Future<List<String>> list();

  /// JSON object strings of the events in batch [id]. Empty if it does not exist.
  Future<List<String>> read(String id);
  Future<bool> remove(String id);

  /// Replaces batch [id] with two finished batches holding [first] and [second].
  Future<void> split(String id, List<String> first, List<String> second);
}
