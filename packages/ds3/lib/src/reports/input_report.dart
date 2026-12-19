/// The 48-byte input report the controller sends the host, without its
/// report ID (0x01):
///
/// | Offset | Meaning                                                  |
/// |--------|----------------------------------------------------------|
/// | 01-03  | Buttons, a bit each: [DS3Input.bit]                      |
/// | 05-08  | Sticks: left X, Y, right X, Y; 128 is centered           |
/// | 0D-18  | Button pressures: [DS3Input.analogByte]                  |
/// | 1E     | 0x05, as a controller sends                              |
/// | 28-2D  | Accelerometer X, Y, Z: 10 bits, big-endian; 511 is still |
/// | 2E-2F  | Gyroscope Z, likewise                                    |
///
/// The rest is 0.
library;

import 'dart:typed_data';

import '../inputs.dart';

/// How often the controller sends the host an input report.
const kInputReportInterval = Duration(milliseconds: 8);

final class InputReport {
  InputReport() {
    _bytes
      ..fillRange(5, 9, 128)
      ..[30] = 0x05;
    setAccel(x: motionCenter, y: motionCenter, z: motionCenter);
    gyroZ = motionCenter;
  }

  /// A motion axis at rest.
  static const motionCenter = 511;

  final Uint8List _bytes = .new(48);

  /// The motion axes are 16-bit big-endian.
  late final ByteData _data = .sublistView(_bytes);

  Uint8List get bytes => _bytes.asUnmodifiableView();

  /// Replaces the whole report, as the bridge does with the app's.
  void update(List<int> newBytes) {
    assert(newBytes.length == 48, 'Input report must be 48 bytes');
    _bytes.setAll(0, newBytes);
  }

  /// Sets [input] to [value], from 0 to 255: a stick axis' position, or a
  /// button's pressure, which presses it when not 0.
  void setInput(DS3Input input, int value) {
    final int clamped = value.clamp(0, 255);
    switch (input) {
      case .leftStickX:
        _bytes[5] = clamped;
      case .leftStickY:
        _bytes[6] = clamped;
      case .rightStickX:
        _bytes[7] = clamped;
      case .rightStickY:
        _bytes[8] = clamped;
      default:
        final int byte = 1 + input.bit ~/ 8;
        final int mask = 1 << input.bit % 8;
        _bytes[byte] = clamped > 0 ? _bytes[byte] | mask : _bytes[byte] & ~mask;
        if (input.hasAnalog) _bytes[input.analogByte] = clamped;
    }
  }

  bool isPressed(DS3Input button) =>
      _bytes[1 + button.bit ~/ 8] & (1 << button.bit % 8) != 0;

  void setLeftStick(DS3Joystick left) {
    setInput(.leftStickX, left.x.toInt());
    setInput(.leftStickY, left.y.toInt());
  }

  void setRightStick(DS3Joystick right) {
    setInput(.rightStickX, right.x.toInt());
    setInput(.rightStickY, right.y.toInt());
  }

  /// Sets the accelerometer axes given, from 0 to 1023.
  void setAccel({int? x, int? y, int? z}) {
    if (x != null) _data.setUint16(40, x);
    if (y != null) _data.setUint16(42, y);
    if (z != null) _data.setUint16(44, z);
  }

  /// Sets the gyroscope's Z axis, from 0 to 1023.
  set gyroZ(int value) => _data.setUint16(46, value);
}
