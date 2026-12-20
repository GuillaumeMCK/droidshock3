import 'dart:math';

import 'package:ds3/ds3.dart';

/// Converts normalized sensor and input values to DS3 wire format.
extension Ds3Conversion on double {
  /// Accelerometer m/s² → DS3 10-bit unsigned (center = 511).
  /// DS3 range: ±2g, sensitivity: 256 LSB/g
  int get toDs3Accel {
    const lsbPerG = 256.0;
    const gravity = 9.80665;
    return (this / gravity * lsbPerG + 511).round().clamp(0, 1023);
  }

  /// Gyroscope rad/s → DS3 10-bit unsigned (center = 511).
  /// DS3 sensitivity: 14.31 LSB/dps
  int get toDs3Gyro {
    const lsbPerDps = 14.31;
    const radToDeg = 180.0 / pi;
    return (this * radToDeg * lsbPerDps + 511).round().clamp(0, 1023);
  }

  /// Analog pressure [0.0–1.0] → DS3 byte (0–255).
  int get toDs3Pressure => (this * 255).round().clamp(0, 255);

  /// Gamepad event value → [input]'s DS3 byte. Gamepads report up as 1.0,
  /// which is 0 on the DS3's Y axes.
  int toDs3Input(DS3Input input) => switch (input) {
    .leftStickY || .rightStickY => (-this).toDs3Stick,
    .leftStickX || .rightStickX => toDs3Stick,
    _ when input.hasAnalog => toDs3Pressure,
    _ => (this >= .1).toDs3Pressure,
  };

  /// Stick axis [-1.0–1.0] → DS3 byte (0–255, center = 128).
  int get toDs3Stick => ((this + 1) / 2 * 255).round().clamp(0, 255);
}

extension Ds3StickConversion on (double, double) {
  /// A DS3's sticks reach nearly a square: in the corners, both axes are at
  /// their end. Most gamepads only reach a circle, .7 on each axis.
  (double, double) get toDs3Range {
    final (x, y) = this;
    final longest = max(x.abs(), y.abs());
    if (longest == 0) return this;
    final scale = min(1, sqrt(x * x + y * y)) / longest;
    return (x * scale, y * scale);
  }
}

extension Ds3ButtonConversion on bool {
  /// Pressed → full pressure (255), released → 0.
  int get toDs3Pressure => this ? 255 : 0;
}
