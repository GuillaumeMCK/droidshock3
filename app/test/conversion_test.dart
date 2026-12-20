import 'dart:math';

import 'package:droidshock3/home/conversion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('converts motion to the scale of a DS3', () {
    expect(0.0.toDs3Accel, 512);
    expect(9.80665.toDs3Accel, 625);
    expect((-9.80665).toDs3Accel, 399);
    expect(100.0.toDs3Accel, 1023);

    expect(0.0.toDs3Gyro, 512);
    expect((pi / 2).toDs3Gyro, 638);
    expect((-pi / 2).toDs3Gyro, 386);
  });
}
