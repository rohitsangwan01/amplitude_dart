import 'package:amplitude_dart/amplitude_dart.dart';
import 'package:flutter/foundation.dart';

/// Logs with [debugPrint].
class FlutterLogger implements Logger {
  FlutterLogger({this.logMode = LogMode.warn, this.tag = 'Amplitude'});

  @override
  LogMode logMode;
  final String tag;

  void _log(LogMode level, String message) {
    if (logMode == LogMode.off || level.index < logMode.index) return;
    debugPrint('[$tag] ${level.name.toUpperCase()}: $message');
  }

  @override
  void debug(String message) => _log(LogMode.debug, message);
  @override
  void info(String message) => _log(LogMode.info, message);
  @override
  void warn(String message) => _log(LogMode.warn, message);
  @override
  void error(String message) => _log(LogMode.error, message);
}

/// Provides a [FlutterLogger]. Default level is [LogMode.warn].
class FlutterLoggerProvider implements LoggerProvider {
  FlutterLoggerProvider({this.logMode = LogMode.warn});
  final LogMode logMode;

  @override
  Logger getLogger(String instanceName) => FlutterLogger(logMode: logMode);
}
