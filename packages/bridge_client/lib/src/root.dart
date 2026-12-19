import 'package:utils/utils.dart';

/// Whether the app is allowed root. Until it is, the root manager asks the
/// user, refuses, or hides `su`: which one depends on the manager and its
/// version, so they all count as a no.
Future<bool> hasRoot() async {
  try {
    return (await su('id -u')).trim() == '0';
  } on CommandException {
    return false;
  }
}

/// Runs [script] as root, and returns its stdout.
///
/// The script goes to su's stdin: every su takes that, Magisk, KernelSU and
/// APatch as well as AOSP's, which has no `-c`.
///
/// Throws a [CommandException] if it exits with an error or is still running
/// after 10 s.
Future<String> su(String script) =>
    runCommand('su', [], input: '$script\nexit\n');
