/// The 48-byte output report the host (PS3) sends the controller, without
/// its report ID (0x01):
///
/// | Offset | Meaning                                                    |
/// |--------|------------------------------------------------------------|
/// | 00     | Unused                                                     |
/// | 01     | Right (weak) motor duration, ~10 ms units, 0xFF = until changed |
/// | 02     | Right motor power: on when not 0                           |
/// | 03     | Left (strong) motor duration, as 01                        |
/// | 04     | Left motor power, 0-255                                    |
/// | 05-08  | Unused                                                     |
/// | 09     | LEDs: bits 1-4 for LEDs 1-4                                |
/// | 0A-1D  | LED 1-4 blink patterns, 5 bytes each                       |
/// | 1E-2F  | Unused                                                     |
library;

import 'dart:typed_data';

/// Rumble intensities from 0 to 1, for [duration]; both 0 is off.
typedef Rumble = ({double low, double high, Duration duration});

final class OutputReport {
  final Uint8List _bytes = .new(48);

  Uint8List get bytes => _bytes.asUnmodifiableView();

  /// Replaces the report with [newBytes] from the host. Hosts may send fewer
  /// than 48 (Linux's hid-sony sends 35): the rest is zeroed.
  void update(List<int> newBytes) {
    if (newBytes.isEmpty || newBytes.length > 48) {
      throw ArgumentError.value(
        newBytes.length,
        'newBytes.length',
        'Output report must be 1 to 48 bytes',
      );
    }
    _bytes
      ..fillRange(0, 48, 0)
      ..setAll(0, newBytes);
  }

  /// The rumble for a dual-motor gamepad: the left (strong) motor drives the
  /// low-frequency one by its power, the right (on or off) motor the
  /// high-frequency one.
  ///
  /// The duration is the longest active motor's; 0xFF, until changed, is
  /// given as 30 s, the most gamepad APIs accept.
  Rumble get rumble {
    final (int rightDuration, int rightPower) = (_bytes[1], _bytes[2]);
    final (int leftDuration, int leftPower) = (_bytes[3], _bytes[4]);
    final bool right = rightDuration > 0 && rightPower > 0;
    final bool left = leftDuration > 0 && leftPower > 0;
    Duration duration(int units) => units == 0xFF
        ? const Duration(seconds: 30)
        : Duration(milliseconds: units * 10);
    return (
      low: left ? leftPower / 0xFF : 0,
      high: right ? 1 : 0,
      duration: [
        if (left) duration(leftDuration),
        if (right) duration(rightDuration),
      ].fold(Duration.zero, (Duration a, Duration b) => a > b ? a : b),
    );
  }

  /// Whether LEDs 1 to 4 are on.
  List<bool> get ledStates => [
    for (int led = 1; led <= 4; led++) _bytes[9] & (1 << led) != 0,
  ];

  @override
  String toString() =>
      'OutputReport(rumble: $rumble, '
      'LEDs: ${ledStates.map((bool on) => on ? '●' : '○').join(' ')})';
}
