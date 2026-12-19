import 'dart:async';

/// Checks [condition] every [interval] until it holds, for at most
/// [timeout]. Returns whether it held.
Future<bool> waitUntil(
  FutureOr<bool> Function() condition, {
  required Duration timeout,
  Duration interval = const Duration(milliseconds: 50),
}) async {
  final Stopwatch waited = Stopwatch()..start();
  while (!await condition()) {
    if (waited.elapsed > timeout) return false;
    await Future<void>.delayed(interval);
  }
  return true;
}
