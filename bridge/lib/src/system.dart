/// What the bridge needs from Android, done here rather than in the app's
/// shell script, so it's checked and logged the same way on every device.
library;

import 'dart:io';

import 'package:utils/utils.dart';
import 'package:bridge_protocol/bridge_protocol.dart';

import 'logger.dart';

Future<String> getprop(String name) async =>
    (await runCommand('getprop', [name])).trim();

Future<void> setprop(String name, String value) =>
    runCommand('setprop', [name, value]);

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
    if (!await _exited(previous, const Duration(seconds: 3))) {
      log.warn('It ignored SIGTERM: killing it');
      Process.killPid(previous, .sigkill);
      await _exited(previous, const Duration(seconds: 1));
    }
  }
  if (processFile.existsSync()) processFile.deleteSync();
}

/// Where configfs is mounted, from /proc/mounts.
List<String> configfsMounts() => [
  for (final String line in File('/proc/mounts').readAsLinesSync())
    if (line.split(' ') case [_, final String path, 'configfs', ...]) path,
];

/// Mounts configfs at /sys/kernel/config if Android hasn't, anywhere: it
/// mounts it at /config, which usb_gadget finds in /proc/mounts.
Future<void> mountConfigfs() async {
  if (configfsMounts().isNotEmpty) return;
  log.info('Mounting configfs at /sys/kernel/config');
  await runCommand('mount', ['-t', 'configfs', 'none', '/sys/kernel/config']);
}

/// The `sys.usb.config` to give USB back with, read before [takeUsb].
Future<String> androidUsbConfig() async {
  final String config = await getprop('persist.sys.usb.config');
  return config.isEmpty ? getprop('sys.usb.config') : config;
}

/// Takes the USB controller from Android's own gadget (adb, MTP...). Even if
/// it fails, [giveUsbBack] must follow.
Future<void> takeUsb() async {
  await setprop('sys.usb.config', 'none');
  // Android unbinds its gadget asynchronously.
  if (!await waitUntil(
    () async => await getprop('sys.usb.state') == 'none',
    timeout: const Duration(seconds: 3),
    interval: const Duration(milliseconds: 100),
  )) {
    log.warn('sys.usb.state still not none after 3 s');
  }
  log.info('Took USB from Android');
}

Future<void> giveUsbBack(String config) async {
  try {
    await setprop('sys.usb.config', config);
    log.info('Gave USB back to Android ($config)');
  } on CommandException catch (err, st) {
    log.error('Failed to give USB back:', err, st);
  }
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
