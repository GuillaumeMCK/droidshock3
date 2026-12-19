import 'dart:io';

/// A USB gadget in configfs, bound to the USB controller [udc].
typedef BoundGadget = ({String path, String udc});

/// The gadgets in [root], a configfs `usb_gadget` directory, that hold a USB
/// controller. Android's own is usually `g1`.
List<BoundGadget> boundGadgets(String root) {
  final Directory directory = Directory(root);
  if (!directory.existsSync()) return const [];
  return [
    for (final Directory gadget in directory.listSync().whereType<Directory>())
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
