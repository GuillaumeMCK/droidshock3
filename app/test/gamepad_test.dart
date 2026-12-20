import 'package:droidshock3/gamepad/gamepad_profile.dart';
import 'package:droidshock3/gamepad/gamepad_profiles_cubit.dart';
import 'package:droidshock3/gamepad/gamepad_settings.dart';
import 'package:droidshock3/home/conversion.dart';
import 'package:droidshock3/gamepad/gamepad_state.dart';
import 'package:ds3_reports/ds3_reports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';

import 'memory_storage.dart';

class _FakeGamepad extends Fake implements GamepadController {
  @override
  String get name => 'Gamepad';
}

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
    final gamepad = GamepadState(
      _FakeGamepad(),
      GamepadProfilesCubit(storage: MemoryStorage()),
    )..remap(.l2, .cross);
    expect(gamepad.mapping[GamepadButton.leftTrigger], DS3Input.cross);
    expect(gamepad.mapping[GamepadAxis.leftTrigger], DS3Input.cross);
    expect(gamepad.mapping[GamepadButton.a], DS3Input.l2);

    gamepad.remap(.l2, .cross);
    expect(gamepad.mapping, defaultMapping);
  });

  test('default settings change nothing', () {
    for (final (x, y) in [(0.0, 0.0), (.01, 0.0), (-.3, .6), (1.0, -1.0)]) {
      final (outputX, outputY) = const StickSettings().apply(x, y);
      expect(outputX, closeTo(x, 1e-9));
      expect(outputY, closeTo(y, 1e-9));
    }
    for (final value in [0.0, .01, .5, 1.0]) {
      expect(const TriggerSettings().apply(value), value);
    }
  });

  test('stick settings', () {
    const zones = StickSettings(deadZone: .2, outerDeadZone: .3);
    expect(zones.apply(.2, 0), (0, 0));
    expect(zones.apply(.45, 0).$1, closeTo(.5, 1e-9));
    expect(zones.apply(0, -.7).$2, closeTo(-1, 1e-9));
    final (x, y) = zones.apply(.8, .4);
    expect(x / y, closeTo(2, 1e-9));

    expect(const StickSettings(curve: 2).apply(.5, 0).$1, closeTo(.25, 1e-9));
    expect(const StickSettings(curve: 2).apply(1, 0).$1, 1);
    expect(const StickSettings(invertY: true).apply(.5, .5).$2, lessThan(0));
    expect(const StickSettings(invertY: true).apply(.5, .5).$1, greaterThan(0));
  });

  test('trigger settings', () {
    const triggers = TriggerSettings(deadZone: .2, outerDeadZone: .3);
    expect(triggers.apply(.2), 0);
    expect(triggers.apply(.45), closeTo(.5, 1e-9));
    expect(triggers.apply(.8), 1);
  });

  test('saves the profile of each gamepad', () {
    final storage = MemoryStorage();
    final gamepad = GamepadState(
      _FakeGamepad(),
      GamepadProfilesCubit(storage: storage),
    )..remap(.l2, .cross);
    gamepad.profile = gamepad.profile.copyWith(
      leftStick: const .new(deadZone: .1, outerDeadZone: .2, curve: 1.5),
      rightStick: const .new(invertX: true, invertY: true),
      triggers: const .new(deadZone: .3, outerDeadZone: .05),
    );

    final profiles = GamepadProfilesCubit(storage: storage);
    expect(profiles.of('Gamepad'), gamepad.profile);
    expect(profiles.of('Another'), const GamepadProfile());

    gamepad.restoreSettings();
    expect(gamepad.profile.leftStick, const StickSettings());
    expect(gamepad.mapping[GamepadButton.a], DS3Input.l2);
  });

  test('replaces what it cannot read in a saved profile', () {
    final profile = GamepadProfile.fromJson(const {
      'mapping': {'GamepadButton.a': 'gone', 'GamepadButton.b': 'cross'},
      'leftStick': {'deadZone': 7, 'curve': 'fast'},
      'triggers': 3,
    });
    expect(profile.mapping[GamepadButton.a], DS3Input.cross);
    expect(profile.mapping[GamepadButton.b], DS3Input.cross);
    expect(
      profile.leftStick,
      const StickSettings(deadZone: StickSettings.maxDeadZone),
    );
    expect(profile.triggers, const TriggerSettings());
  });
}
