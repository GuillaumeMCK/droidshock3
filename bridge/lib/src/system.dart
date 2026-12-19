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
Future<String> androidUsbConfig() async => usbConfigToRestore(
  current: await getprop('sys.usb.config'),
  persistent: await getprop('persist.sys.usb.config'),
  adbEnabled: await _adbEnabled(),
);

/// [current], unless a bridge that was killed left it at `none`: then
/// [persistent], the one Android boots with. That one may lack adb, which
/// Android adds to [current] only, so it's added if [adbEnabled].
String usbConfigToRestore({
  required String current,
  required String persistent,
  required bool adbEnabled,
}) {
  List<String> functions(String config) => [
    for (final String function in config.split(','))
      if (function.isNotEmpty && function != 'none') function,
  ];
  final List<String> live = functions(current);
  final List<String> restored = live.isEmpty ? functions(persistent) : live;
  if (adbEnabled && !restored.contains('adb')) restored.add('adb');
  return restored.isEmpty ? 'none' : restored.join(',');
}

/// Whether USB debugging is on in Android's settings.
Future<bool> _adbEnabled() async {
  try {
    final String enabled = await runCommand('settings', [
      'get',
      'global',
      'adb_enabled',
    ]);
    return enabled.trim() == '1';
  } on CommandException catch (err, st) {
    log.error('Failed to read whether USB debugging is on:', err, st);
    return false;
  }
}

/// Takes the USB controller from Android's own gadget (adb, MTP...). Even if
/// it fails, [giveUsbBack] must follow.
Future<void> takeUsb() async {
  await _setUsbConfig('none', timeout: const Duration(seconds: 3));
  log.info('Took USB from Android');
}

/// Gives USB back, through `none` as Android does: that clears the functions
/// of the config it may have set meanwhile, thinking USB was unplugged.
Future<void> giveUsbBack(String config) async {
  try {
    log.info('sys.usb.config is now ${await getprop('sys.usb.config')}');
    await _setUsbConfig('none', timeout: const Duration(seconds: 1));
    await _setUsbConfig(config, timeout: const Duration(seconds: 1));
    log.info('Gave USB back to Android ($config)');
  } on CommandException catch (err, st) {
    log.error('Failed to give USB back:', err, st);
  }
}

/// Sets `sys.usb.config`, and waits for Android to apply it, which it does
/// asynchronously.
Future<void> _setUsbConfig(String config, {required Duration timeout}) async {
  await setprop('sys.usb.config', config);
  if (!await waitUntil(
    () async => await getprop('sys.usb.state') == config,
    timeout: timeout,
    interval: const Duration(milliseconds: 100),
  )) {
    log.warn(
      'sys.usb.state is still ${await getprop('sys.usb.state')}, not $config, '
      'after ${timeout.inSeconds} s',
    );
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
