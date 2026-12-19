import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A command that failed, timed out, or couldn't start.
final class CommandException(
  final String command,
  final String reason, {
  final String output = '',
}) implements Exception {
  @override
  String toString() => [
    '$reason: $command',
    if (output.trim() case final String output when output.isNotEmpty) output,
  ].join('\n');
}

/// Runs [executable], with [input] on its stdin, and returns its stdout once
/// it exits with 0.
///
/// Its exit code decides, not what it writes to stderr: tools and su
/// implementations differ in what they print. Throws a [CommandException],
/// with its output, when it exits with another code, can't start, or is
/// still running after [timeout], which kills it.
Future<String> runCommand(
  String executable,
  List<String> arguments, {
  String? input,
  Duration timeout = const Duration(seconds: 10),
}) async {
  final String command = [
    executable,
    ...arguments,
    if (input != null) '<<< ${input.trim().split('\n').join('; ')}',
  ].join(' ');
  final Process process;
  try {
    process = await Process.start(executable, arguments);
  } on ProcessException catch (err) {
    throw CommandException(command, 'Failed to start (${err.message})');
  }
  final Future<String> stdout = process.stdout.transform(utf8.decoder).join();
  final Future<String> stderr = process.stderr.transform(utf8.decoder).join();
  if (input != null) process.stdin.write(input);
  try {
    await process.stdin.close();
  } on Object catch (_) {
    // It exited before reading it all: its exit code tells.
  }

  final int? exitCode = await process.exitCode
      .then<int?>((int code) => code)
      .timeout(timeout, onTimeout: () => null);
  if (exitCode == null) process.kill(.sigkill);
  final [String out, String err] = await [
    _drained(stdout),
    _drained(stderr),
  ].wait;
  final String output = [out, err].join('\n');
  return switch (exitCode) {
    0 => out,
    null => throw CommandException(
      command,
      'Timed out after ${timeout.inSeconds} s',
      output: output,
    ),
    final int code => throw CommandException(
      command,
      'Exited with $code',
      output: output,
    ),
  };
}

/// [output] once its pipe closes, which a child left running in the
/// background may delay forever: past a second after the exit, what's known.
Future<String> _drained(Future<String> output) =>
    output.timeout(const Duration(seconds: 1), onTimeout: () => '');
