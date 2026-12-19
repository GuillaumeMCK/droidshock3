import 'dart:io';

import 'package:utils/utils.dart';

import 'system.dart';

/// What a bug report needs to know about the device, one `name: value` per
/// line. Best-effort: what can't be read shows as `?`.
Future<String> describeDevice() async {
  final List<String> configfs = configfsMounts();
  final String? gadgets = configfs.isEmpty
      ? null
      : '${configfs.first}/usb_gadget';
  final Map<String, String> lines = {
    'Device':
        '${await _prop('ro.product.manufacturer')} '
        '${await _prop('ro.product.model')}',
    'Android':
        '${await _prop('ro.build.version.release')} '
        '(SDK ${await _prop('ro.build.version.sdk')})',
    'Kernel': _read('/proc/sys/kernel/osrelease'),
    'Root': '${_rootManager()} (su -v: ${await _suVersion()})',
    'SELinux': switch (_read('/sys/fs/selinux/enforce')) {
      '1' => 'enforcing',
      '0' => 'permissive',
      final String other => other,
    },
    'configfs': configfs.isEmpty ? 'not mounted' : configfs.join(', '),
    // Its module loads when a gadget first uses it.
    'FunctionFS': _read('/proc/filesystems').contains('\tfunctionfs')
        ? 'loaded'
        : 'not loaded yet',
    'USB controllers': _list('/sys/class/udc').join(', '),
    'Gadgets': gadgets == null
        ? '-'
        : _list(gadgets)
              .map(
                (String name) => '$name (UDC: ${_read('$gadgets/$name/UDC')})',
              )
              .join(', '),
    'USB props':
        'config=${await _prop('sys.usb.config')}, '
        'state=${await _prop('sys.usb.state')}, '
        'persist=${await _prop('persist.sys.usb.config')}, '
        'controller=${await _prop('sys.usb.controller')}',
  };
  return [
    for (final MapEntry(:String key, :String value) in lines.entries)
      '$key: $value',
  ].join('\n');
}

String _rootManager() {
  for (final (String dir, String name) in [
    ('/data/adb/magisk', 'Magisk'),
    ('/data/adb/ksu', 'KernelSU'),
    ('/data/adb/ap', 'APatch'),
  ]) {
    if (Directory(dir).existsSync()) return name;
  }
  return 'unknown';
}

Future<String> _prop(String name) => _orUnknown(getprop(name));

Future<String> _suVersion() async => (await _orUnknown(
  runCommand('su', ['-v'], timeout: const Duration(seconds: 2)),
)).trim();

Future<String> _orUnknown(Future<String> value) async {
  try {
    return await value;
  } on CommandException {
    return '?';
  }
}

String _read(String path) {
  try {
    return File(path).readAsStringSync().trim();
  } on FileSystemException {
    return '?';
  }
}

List<String> _list(String path) {
  try {
    return [
      for (final FileSystemEntity entry in Directory(path).listSync())
        entry.uri.pathSegments.lastWhere((String s) => s.isNotEmpty),
    ]..sort();
  } on FileSystemException {
    return ['?'];
  }
}
