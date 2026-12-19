/// The DualShock 3's buttons and stick axes, buttons in the order of their
/// bits in the input report: SELECT, L3, R3, START, UP, RIGHT, DOWN, LEFT,
/// then L2, R2, L1, R1, TRIANGLE, CIRCLE, CROSS, SQUARE, then PS.
enum DS3Input {
  select,
  l3,
  r3,
  start,
  up,
  right,
  down,
  left,
  l2,
  r2,
  l1,
  r1,
  triangle,
  circle,
  cross,
  square,
  ps,
  leftStickX,
  leftStickY,
  rightStickX,
  rightStickY;

  /// The button's bit in the input report's buttons, bytes 1 to 3.
  int get bit {
    assert(index <= ps.index, '$name is a stick axis: it has no bit');
    return index;
  }

  /// Whether the button reports how hard it's pressed: the D-pad, the
  /// shoulder buttons and the face buttons.
  bool get hasAnalog => index >= up.index && index <= square.index;

  /// Where the button's pressure is in the input report: from 14 for UP to
  /// 25 for SQUARE.
  int get analogByte {
    assert(hasAnalog, '$name has no pressure byte');
    return bit + 9;
  }

  bool get isLeftStick => this == leftStickX || this == leftStickY;

  bool get isRightStick => this == rightStickX || this == rightStickY;
}

/// A stick position: each axis from 0 to 255, 128 centered.
typedef DS3Joystick = ({num x, num y});
