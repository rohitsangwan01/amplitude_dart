import 'dart:io';

import 'package:amplitude_dart/amplitude_dart.dart';
import 'package:amplitude_dart/io.dart';
import 'package:path_provider/path_provider.dart';

Future<Directory>? _baseDirectory;

/// `<application support directory>/amplitude`.
Future<Directory> amplitudeDirectory() => _baseDirectory ??=
    getApplicationSupportDirectory().then((dir) => Directory('${dir.path}/amplitude'));

/// Mobile and desktop: events and metadata in files.
StorageProvider defaultStorageProvider() => FileStorageProvider(amplitudeDirectory);

/// Mobile and desktop: identity in a file.
IdentityStorageProvider defaultIdentityStorageProvider() => FileIdentityStorageProvider(amplitudeDirectory);
