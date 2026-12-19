import 'dart:io';

import 'package:utils/utils.dart';

import 'logger.dart';

/// A USB gadget in configfs, bound to the USB controller [udc].
typedef BoundGadget = ({String path, String udc});

/// Where configfs is mounted, from /proc/mounts; null if it isn't.
String? configfsPath() {
  for (final String line in File('/proc/mounts').readAsLinesSync()) {
    if (line.split(' ') case [_, final String path, 'configfs', ...]) {
      return path;
    }
  }
  return null;
}

/// Mounts configfs at /sys/kernel/config if Android hasn't, anywhere: it
/// mounts it at /config, which usb_gadget finds in /proc/mounts.
Future<void> mountConfigfs() async {
  if (configfsPath() != null) return;
  log.info('Mounting configfs at /sys/kernel/config');
  await runCommand('mount', ['-t', 'configfs', 'none', '/sys/kernel/config']);
}

/// The gadgets that hold a USB controller, in [configfs].
List<BoundGadget> boundGadgets(String? configfs) {
  final Directory gadgets = Directory('$configfs/usb_gadget');
  if (configfs == null || !gadgets.existsSync()) return const [];
  return [
    for (final Directory gadget in gadgets.listSync().whereType<Directory>())
      if (_readUdc(gadget.path) case final String udc when udc.isNotEmpty)
        (path: gadget.path, udc: udc),
  ];
}

/// Takes its USB controller from [gadget].
void unbindGadget(BoundGadget gadget) =>
    File('${gadget.path}/UDC').writeAsStringSync('\n');

/// Gives [gadget] its USB controller back. Throws a [FileSystemException] if
/// the kernel refuses: it's held, or the gadget has lost its functions.
void rebindGadget(BoundGadget gadget) =>
    File('${gadget.path}/UDC').writeAsStringSync(gadget.udc);

String _readUdc(String gadget) {
  try {
    return File('$gadget/UDC').readAsStringSync().trim();
  } on FileSystemException {
    return ''; // Removed since it was listed.
  }
}
