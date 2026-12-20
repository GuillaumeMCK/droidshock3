import 'dart:typed_data';

import 'package:ds3_reports/ds3_reports.dart';
import 'package:ds3_gadget/ds3_gadget.dart';
import 'package:test/test.dart';

void main() {
  test('calibrates the motion sensors as the app emulates them', () {
    // The page the PS3 asks for.
    final features = Dualshock3().features
      ..setSensorState(Uint8List(48)..setAll(4, [0x03, 0x01, 0xA0]));
    final page = ByteData.sublistView(features.getSensorConfig(), 0x11);
    final values = [for (var i = 0; i < 8; i++) page.getUint16(2 * i)];
    const zero = InputReport.motionCenter;
    expect(values.sublist(0, 7), [
      for (var axis = 0; axis < 3; axis++) ...[zero, zero - 113],
      zero,
    ]);
  });
}
