import 'dart:io';

import 'package:bridge/bridge.dart';
import 'package:test/test.dart';

/// A directory stands in for configfs: the kernel's refusals aren't covered.
void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('usb_gadget'));
  tearDown(() => root.deleteSync(recursive: true));

  File udc(String gadget, String controller) => File('${root.path}/$gadget/UDC')
    ..createSync(recursive: true)
    ..writeAsStringSync('$controller\n');

  test('finds only the gadgets that hold a controller', () {
    udc('g1', 'a600000.dwc3');
    udc('g2', '');
    Directory('${root.path}/g3').createSync();
    expect(boundGadgets(root.path), [
      (path: '${root.path}/g1', udc: 'a600000.dwc3'),
    ]);
  });

  test('finds none without configfs', () {
    expect(boundGadgets('${root.path}/missing'), isEmpty);
  });

  test('unbinds a gadget, then binds it to the same controller', () {
    final File file = udc('g1', 'a600000.dwc3');
    final BoundGadget gadget = boundGadgets(root.path).single;

    unbindGadget(gadget);
    expect(file.readAsStringSync(), '\n');
    expect(boundGadgets(root.path), isEmpty);

    rebindGadget(gadget);
    expect(boundGadgets(root.path), [gadget]);
  });

  test('fails to bind a gadget that was removed', () {
    expect(
      () => rebindGadget((path: '${root.path}/g1', udc: 'a600000.dwc3')),
      throwsA(isA<FileSystemException>()),
    );
  });
}
