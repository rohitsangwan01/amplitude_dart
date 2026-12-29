/// Amplitude analytics for Flutter, written in Dart.
///
/// Re-exports the core SDK (`package:amplitude_dart`) with Flutter versions of
/// [Amplitude] and [Configuration].
library;

export 'package:amplitude_dart/amplitude_dart.dart' hide Amplitude, Configuration;

export 'src/amplitude.dart';
export 'src/amplitude_navigator_observer.dart';
export 'src/configuration.dart';
export 'src/constants.dart';
export 'src/context/device_context.dart';
export 'src/flutter_logger.dart';
export 'src/plugins/flutter_context_plugin.dart';
export 'src/plugins/flutter_lifecycle_plugin.dart';
export 'src/session_timeline.dart';
export 'src/storage/shared_preferences_store.dart';
