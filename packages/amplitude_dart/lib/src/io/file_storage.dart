import 'dart:io';

import '../amplitude.dart';
import '../identity/identity_storage.dart';
import '../storage/batch_storage.dart';
import '../storage/storage.dart';
import 'file_event_batch_store.dart';
import 'file_key_value_store.dart';

/// Stores events in files under [baseDirectory]/`<prefix>`/`<instanceName>`.
///
/// [baseDirectory] may resolve asynchronously, e.g. from `path_provider`.
class FileStorageProvider implements StorageProvider {
  FileStorageProvider(this.baseDirectory);

  /// Convenience constructor for a known directory.
  FileStorageProvider.directory(Directory directory) : baseDirectory = (() async => directory);

  final Future<Directory> Function() baseDirectory;

  @override
  Storage getStorage(Amplitude amplitude, {String? prefix}) {
    final storagePrefix = prefix ?? 'amplitude-dart';
    final instance = amplitude.configuration.instanceName.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    Future<Directory> dir(String child) async =>
        Directory('${(await baseDirectory()).path}/$storagePrefix/$instance/$child');
    Future<File> metaFile() async => File('${(await dir('')).path}/$storagePrefix-$instance.json');
    return BatchStorage(
      batches: FileEventBatchStore(() => dir('events'), instance),
      keyValueStore: FileKeyValueStore.lazy(metaFile),
      storageKey: instance,
      logger: amplitude.logger,
    );
  }
}

/// Persists identity in a JSON file under [baseDirectory].
class FileIdentityStorageProvider implements IdentityStorageProvider {
  FileIdentityStorageProvider(this.baseDirectory);

  FileIdentityStorageProvider.directory(Directory directory) : baseDirectory = (() async => directory);

  final Future<Directory> Function() baseDirectory;

  @override
  IdentityStorage getIdentityStorage(IdentityConfiguration configuration) {
    final instance = configuration.instanceName.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    return KeyValueIdentityStorage(
      FileKeyValueStore.lazy(() async => File('${(await baseDirectory()).path}/amplitude-identity-$instance.json')),
      configuration.instanceName,
    );
  }
}
