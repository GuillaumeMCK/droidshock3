import 'dart:io';

import 'package:bridge/bridge.dart';
import 'package:test/test.dart';

/// A directory stands in for configfs: the kernel's refusals aren't covered.
void main() {
  late Directory configfs;

  setUp(() => configfs = Directory.systemTemp.createTempSync('configfs'));
  tearDown(() => configfs.deleteSync(recursive: true));

  File udc(String gadget, String controller) =>
      File('${configfs.path}/usb_gadget/$gadget/UDC')
        ..createSync(recursive: true)
        ..writeAsStringSync('$controller\n');

  test('finds only the gadgets that hold a controller', () {
    udc('g1', 'a600000.dwc3');
    udc('g2', '');
    Directory('${configfs.path}/usb_gadget/g3').createSync();
    expect(boundGadgets(configfs.path), [
      (path: '${configfs.path}/usb_gadget/g1', udc: 'a600000.dwc3'),
    ]);
  });

  test('finds none without configfs', () {
    expect(boundGadgets(null), isEmpty);
  });

  test('unbinds a gadget, then binds it to the same controller', () {
    final File file = udc('g1', 'a600000.dwc3');
    final BoundGadget gadget = boundGadgets(configfs.path).single;

    unbindGadget(gadget);
    expect(file.readAsStringSync(), '\n');
    expect(boundGadgets(configfs.path), isEmpty);

    rebindGadget(gadget);
    expect(boundGadgets(configfs.path), [gadget]);
  });

  test('fails to bind a gadget that was removed', () {
    expect(
      () => rebindGadget((
        path: '${configfs.path}/usb_gadget/g1',
        udc: 'a600000.dwc3',
      )),
      throwsA(isA<FileSystemException>()),
    );
  });
}
