import 'dart:io';

import 'package:bridge_protocol/bridge_protocol.dart';
import 'package:utils/utils.dart';

import 'logger.dart';

/// Moves the bridge out of the process group (cgroup) it was started in.
///
/// Android kills a process group as a whole: adbd's when USB stops adb, and
/// with some root managers the app's when it's stopped. The bridge must
/// outlive both to give USB back; its client watchdog stops it instead.
void leaveProcessGroup() {
  for (final String procs in [
    '/sys/fs/cgroup/cgroup.procs', // cgroup v2
    '/acct/cgroup.procs', // cgroup v1
  ]) {
    try {
      File(procs).writeAsStringSync('$pid');
      log.info('Moved to the root process group ($procs)');
      return;
    } on FileSystemException {
      continue;
    }
  }
  log.warn('Could not leave the process group: stopping it stops the bridge');
}

/// Stops the bridge [processFile] names, left running by a previous start:
/// asks it to (SIGTERM, which it cleans up on), then forces it.
Future<void> stopPreviousBridge(File processFile) async {
  if (!processFile.existsSync()) return;
  final int? previous = int.tryParse(
    processFile.readAsStringSync().split(':').first,
  );
  if (previous != null && previous != pid && _isBridge(previous)) {
    log.warn('Stopping the previous bridge (PID $previous)');
    Process.killPid(previous, .sigterm);
    // Giving USB back can take several seconds.
    if (!await _exited(previous, const Duration(seconds: 5))) {
      log.warn('It ignored SIGTERM: killing it');
      Process.killPid(previous, .sigkill);
      await _exited(previous, const Duration(seconds: 1));
    }
  }
  if (processFile.existsSync()) processFile.deleteSync();
}

/// Whether [pid] runs a bridge: the PID in a process file may have been
/// reused since.
bool _isBridge(int pid) {
  try {
    return File('/proc/$pid/cmdline').readAsStringSync().contains(kBridgeDir);
  } on FileSystemException {
    return false;
  }
}

Future<bool> _exited(int pid, Duration timeout) =>
    waitUntil(() => !Directory('/proc/$pid').existsSync(), timeout: timeout);
