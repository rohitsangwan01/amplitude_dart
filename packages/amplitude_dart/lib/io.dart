/// `dart:io` storage for the Amplitude SDK: events, metadata and identity on disk.
///
/// ```dart
/// final dir = Directory('.amplitude');
/// final amplitude = Amplitude(Configuration(
///   apiKey: 'API_KEY',
///   storageProvider: FileStorageProvider.directory(dir),
///   identifyInterceptStorageProvider: FileStorageProvider.directory(dir),
///   identityStorageProvider: FileIdentityStorageProvider.directory(dir),
/// ));
/// ```
library;

export 'src/io/file_event_batch_store.dart';
export 'src/io/file_key_value_store.dart';
export 'src/io/file_storage.dart';
