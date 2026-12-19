/// Set at compile time with `-D<name>=<value>`. Logs are on in debug builds;
/// scripts/build_bridge.dart turns them on for the bridge.
const bool kLogEnabled = bool.fromEnvironment(
  'LOG',
  defaultValue: !bool.fromEnvironment('dart.vm.product'),
);

/// The lowest [LogLevel.value] logged: 0 debug, 1 info, 3 warning, 4 error.
const int kLogLevel = int.fromEnvironment('LOG_LEVEL', defaultValue: 1);

/// Whether to color the level symbols, for terminals.
const bool kLogColors = bool.fromEnvironment('LOG_COLORS');

enum LogLevel {
  debug(0, '?', '\x1b[90m'),
  info(1, '*', '\x1b[38;5;33m'),
  warning(3, '!', '\x1b[38;5;214m'),
  error(4, 'x', '\x1b[38;5;196m');

  const LogLevel(this.value, this.symbol, this.color);

  final int value;
  final String symbol;
  final String color;
}

/// Prints `[symbol] [name] message` lines, from [kLogLevel] up, then the
/// error and stack trace if any. `print` reaches logcat in the app, and the
/// log file in the bridge.
final class const Logger(final String name) {
  void debug(String message, [Object? error, StackTrace? stack]) =>
      _log(.debug, message, error, stack);

  void info(String message, [Object? error, StackTrace? stack]) =>
      _log(.info, message, error, stack);

  void warn(String message, [Object? error, StackTrace? stack]) =>
      _log(.warning, message, error, stack);

  void error(String message, [Object? error, StackTrace? stack]) =>
      _log(.error, message, error, stack);

  void _log(LogLevel level, String message, Object? error, StackTrace? stack) {
    if (level.value < kLogLevel) return;
    final String symbol = kLogColors
        ? '${level.color}[${level.symbol}]\x1b[0m'
        : '[${level.symbol}]';
    print('$symbol [$name] $message');
    if (error != null) print(error);
    if (stack != null) print(stack);
  }
}

/// A `log` named after the class, when [kLogEnabled].
mixin Loggable {
  Logger? get log => kLogEnabled ? Logger('$runtimeType') : null;
}
