import 'package:droidshock3/dualshock3/conversion.dart';
import 'package:droidshock3/gamepad/gamepad_state.dart';
import 'package:ds3/ds3.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';

class _FakeGamepad extends Fake implements GamepadController {}

void main() {
  test('converts gamepad values', () {
    // Up is 1.0 on gamepads, 0 on the DS3.
    expect(1.0.toDs3Input(.leftStickY), 0);
    expect((-1.0).toDs3Input(.rightStickY), 255);
    expect(1.0.toDs3Input(.leftStickX), 255);
    expect(0.0.toDs3Input(.leftStickY), 128);
    expect(.5.toDs3Input(.l2), 128);
    expect(.05.toDs3Input(.start), 0);
    expect(1.0.toDs3Input(.start), 255);
  });

  test('remaps both the button and the axis of a trigger, and back', () {
    final gamepad = GamepadState(_FakeGamepad())..remap(.l2, .cross);
    expect(gamepad.mapping[GamepadButton.leftTrigger], DS3Input.cross);
    expect(gamepad.mapping[GamepadAxis.leftTrigger], DS3Input.cross);
    expect(gamepad.mapping[GamepadButton.a], DS3Input.l2);

    gamepad.remap(.l2, .cross);
    expect(gamepad.mapping, defaultMapping);
  });
}
