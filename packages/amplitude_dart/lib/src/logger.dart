/// Log verbosity, ported from `com.amplitude.common.Logger.LogMode`.
enum LogMode { debug, info, warn, error, off }

/// Logger used by the SDK.
abstract class Logger {
  LogMode get logMode;
  set logMode(LogMode mode);

  void debug(String message);
  void info(String message);
  void warn(String message);
  void error(String message);
}

/// Creates the [Logger] for an Amplitude instance.
abstract class LoggerProvider {
  Logger getLogger(String instanceName);
}

/// Logger that prints to stdout. Default level is [LogMode.info].
class ConsoleLogger implements Logger {
  ConsoleLogger({this.logMode = LogMode.info, this.tag = 'Amplitude'});

  /// A shared logger for code that has no instance context.
  static final ConsoleLogger shared = ConsoleLogger();

  @override
  LogMode logMode;

  final String tag;

  void _log(LogMode level, String message) {
    if (logMode == LogMode.off || level.index < logMode.index) return;
    // ignore: avoid_print
    print('[$tag] ${level.name.toUpperCase()}: $message');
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

/// Provides a [ConsoleLogger] per instance.
class ConsoleLoggerProvider implements LoggerProvider {
  ConsoleLoggerProvider({this.logMode = LogMode.info});
  final LogMode logMode;

  @override
  Logger getLogger(String instanceName) => ConsoleLogger(logMode: logMode);
}
