import 'dart:io';

import 'package:bridge_protocol/bridge_protocol.dart';
import 'package:utils/utils.dart';

import 'root.dart';

/// The bridge on the device: installs and starts it as root, and stops it.
///
/// Only installs and starts it: the bridge does the rest itself, logged. Its
/// process file and log are in [tempDir], where the app can read them.
final class BridgeProcess(
  final String tempDir, {

  /// Runs a script as root: [su], but for tests.
  final Future<String> Function(String script) runAsRoot = su,
}) {
  /// How long the bridge may take to start listening: it may first stop a
  /// previous one, and wait for Android to free USB.
  static const startTimeout = Duration(seconds: 15);

  static const _executable = '$kBridgeDir/bridge';

  String get logPath => '$tempDir/bridge.log';

  /// `<pid>:<port>`, while the bridge runs.
  String get _processPath => '$tempDir/process';

  /// Installs [executable] and starts it, to stop once [clientPid] exits.
  /// Returns the port it listens on.
  Future<int> start(List<int> executable, {required int clientPid}) async {
    final String upload = '$tempDir/bridge';
    await File(upload).writeAsBytes(executable);
    final String? previous = _read(_processPath);
    await runAsRoot(
      'mkdir -p $kBridgeDir && mv -f $upload $_executable && '
      'chmod 0755 $_executable && '
      '{ nohup $_executable --process-path $_processPath '
      '--client-pid $clientPid < /dev/null > $logPath 2>&1 & }',
    );
    final String process = await _waitForStart(previous);
    return int.parse(process.split(':').last);
  }

  /// Waits for the bridge to write a new process file, and returns it, or to
  /// fail, which its log says.
  Future<String> _waitForStart(String? previous) async {
    String? started() => switch (_read(_processPath)) {
      final String process when process.isNotEmpty && process != previous =>
        process,
      _ => null,
    };
    bool failed() => _read(logPath)?.contains(kBridgeFatalError) ?? false;

    await waitUntil(
      () => started() != null || failed(),
      timeout: startTimeout,
      interval: const Duration(milliseconds: 100),
    );
    if (started() case final String process) return process;
    final String log = _read(logPath) ?? '';
    throw failed()
        ? Exception('The bridge failed to start:\n$log')
        : Exception(
            'The bridge didn\'t start in ${startTimeout.inSeconds} s:\n$log',
          );
  }

  /// Waits for the bridge to exit, which it does once its client tells it
  /// to, else stops it: SIGTERM, which it cleans up on, then SIGKILL.
  Future<void> stop() async {
    if (await _exited()) return;
    final String pid = _read(_processPath)!.split(':').first;
    // Only a bridge: the PID may have been reused since.
    String ifBridge(String command) =>
        'grep -q $kBridgeDir /proc/$pid/cmdline 2>/dev/null && '
        '$command || true';

    await runAsRoot(ifBridge('kill -TERM $pid'));
    if (await _exited()) return;
    await runAsRoot('${ifBridge('kill -KILL $pid')}; rm -f $_processPath');
  }

  /// Whether the bridge deletes its process file, which it does last,
  /// within 5 s: giving USB back can take several.
  Future<bool> _exited() => waitUntil(
    () => !File(_processPath).existsSync(),
    timeout: const Duration(seconds: 5),
  );

  static String? _read(String path) {
    final File file = File(path);
    return file.existsSync() ? file.readAsStringSync() : null;
  }
}
