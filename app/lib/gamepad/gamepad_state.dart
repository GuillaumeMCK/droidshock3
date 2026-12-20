import 'package:ds3_reports/ds3_reports.dart';
import 'package:gamepads/gamepads.dart';

import '/home/conversion.dart';
import 'gamepad_profile.dart';
import 'gamepad_profiles_cubit.dart';
import 'gamepad_settings.dart';

enum GamepadStick {
  left(GamepadAxis.leftStickX, GamepadAxis.leftStickY),
  right(GamepadAxis.rightStickX, GamepadAxis.rightStickY);

  const GamepadStick(this.x, this.y);

  final GamepadAxis x;
  final GamepadAxis y;
}

/// A connected gamepad, with its profile applied to what it sends.
class GamepadState {
  GamepadState(this.gamepad, this._profiles);

  final GamepadController gamepad;
  final GamepadProfilesCubit _profiles;

  /// The axes, as the gamepad last sent them: it sends one at a time, and the
  /// dead zones of a stick need both.
  final Map<GamepadAxis, double> _axes = {};

  final Set<GamepadButton> _analogTriggers = {};

  String get id => gamepad.id;

  String get name => gamepad.name;

  GamepadProfile get profile => _profiles.of(name);

  set profile(GamepadProfile profile) => _profiles.save(name, profile);

  Map<Enum, DS3Input> get mapping => profile.mapping;

  StickSettings settingsOf(GamepadStick stick) => switch (stick) {
    .left => profile.leftStick,
    .right => profile.rightStick,
  };

  void setStick(GamepadStick stick, StickSettings settings) =>
      profile = switch (stick) {
        .left => profile.copyWith(leftStick: settings),
        .right => profile.copyWith(rightStick: settings),
      };

  /// Where [stick] is, without its settings applied.
  (double, double) positionOf(GamepadStick stick) =>
      (_axes[stick.x] ?? 0, _axes[stick.y] ?? 0);

  /// How far [trigger] is pressed, from 0 to 1, without its settings applied.
  double pressureOf(GamepadAxis trigger) => _axes[trigger] ?? 0;

  /// Swaps [a] and [b], for every gamepad input mapped to them: triggers
  /// have two, a button and an axis.
  void remap(DS3Input a, DS3Input b) => profile = profile.copyWith(
    mapping: {
      for (final MapEntry(:key, :value) in mapping.entries)
        key: switch (value) {
          _ when value == a => b,
          _ when value == b => a,
          _ => value,
        },
    },
  );

  void restoreMap() => profile = profile.copyWith(mapping: defaultMapping);

  void restoreSettings() => profile = GamepadProfile(mapping: mapping);

  Stream<(DS3Input, double)> get onEvent => Gamepads.normalizedEvents
      .where((e) => e.gamepadId == id) // Only events for this gamepad.
      .expand(_applySettings)
      .map((e) {
        final (input, value) = e;
        final ds3Input = mapping[input];
        if (ds3Input == null) throw AssertionError('Unknown gamepad input');
        return (ds3Input, value);
      });

  List<(Enum?, double)> _applySettings(NormalizedGamepadEvent event) {
    final NormalizedGamepadEvent(:axis, :button, :value) = event;
    if (button != null) {
      // Most gamepads send both: the button would override the pressure.
      return [if (!_analogTriggers.contains(button)) (button, value)];
    }
    switch (axis) {
      case .leftStickX || .leftStickY:
        _axes[axis!] = value;
        return _applyStick(.left);
      case .rightStickX || .rightStickY:
        _axes[axis!] = value;
        return _applyStick(.right);
      case .leftTrigger || .rightTrigger:
        _axes[axis!] = value;
        if (value > 0) {
          _analogTriggers.add(
            axis == .leftTrigger
                ? GamepadButton.leftTrigger
                : GamepadButton.rightTrigger,
          );
        }
        return [(axis, profile.triggers.apply(value))];
      case null:
        return [(null, value)];
    }
  }

  List<(Enum?, double)> _applyStick(GamepadStick stick) {
    final (x, y) = positionOf(stick);
    final (outputX, outputY) = settingsOf(stick).apply(x, y).toDs3Range;
    return [(stick.x, outputX), (stick.y, outputY)];
  }

  Stream<(DS3Input, double)> get onPressed {
    const debounce = Duration(milliseconds: 200);
    const threshold = .25;
    DateTime? last;
    return onEvent.where((e) {
      if (e.$2.abs() <= threshold) {
        return false;
      }
      final now = DateTime.now();
      if (last case DateTime d when now.difference(d) < debounce) {
        return false;
      }
      last = now;
      return true;
    });
  }
}
