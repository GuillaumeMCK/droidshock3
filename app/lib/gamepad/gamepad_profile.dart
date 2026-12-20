import 'package:ds3_reports/ds3_reports.dart';
import 'package:flutter/foundation.dart';
import 'package:gamepads/gamepads.dart';

import 'gamepad_settings.dart';

const defaultMapping = {
  GamepadButton.dpadUp: DS3Input.up,
  GamepadButton.dpadRight: DS3Input.right,
  GamepadButton.dpadDown: DS3Input.down,
  GamepadButton.dpadLeft: DS3Input.left,
  GamepadButton.leftTrigger: DS3Input.l2,
  GamepadButton.rightTrigger: DS3Input.r2,
  GamepadAxis.rightTrigger: DS3Input.r2,
  GamepadAxis.leftTrigger: DS3Input.l2,
  GamepadButton.leftBumper: DS3Input.l1,
  GamepadButton.rightBumper: DS3Input.r1,
  GamepadButton.leftStick: DS3Input.l3,
  GamepadButton.rightStick: DS3Input.r3,
  GamepadAxis.rightStickX: DS3Input.rightStickX,
  GamepadAxis.rightStickY: DS3Input.rightStickY,
  GamepadAxis.leftStickX: DS3Input.leftStickX,
  GamepadAxis.leftStickY: DS3Input.leftStickY,
  GamepadButton.x: DS3Input.square,
  GamepadButton.a: DS3Input.cross,
  GamepadButton.b: DS3Input.circle,
  GamepadButton.y: DS3Input.triangle,
  GamepadButton.home: DS3Input.ps,
  GamepadButton.back: DS3Input.select,
  GamepadButton.start: DS3Input.start,
};

final class GamepadProfile {
  const GamepadProfile({
    this.mapping = defaultMapping,
    this.leftStick = const .new(),
    this.rightStick = const .new(),
    this.triggers = const .new(),
  });

  factory GamepadProfile.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> mapping = _object(json['mapping']);
    final Map<String, DS3Input> inputs = DS3Input.values.asNameMap();
    return .new(
      mapping: {
        for (final MapEntry(:key, :value) in defaultMapping.entries)
          key: inputs[mapping['$key']] ?? value,
      },
      leftStick: .fromJson(_object(json['leftStick'])),
      rightStick: .fromJson(_object(json['rightStick'])),
      triggers: .fromJson(_object(json['triggers'])),
    );
  }

  final Map<Enum, DS3Input> mapping;

  final StickSettings leftStick;
  final StickSettings rightStick;
  final TriggerSettings triggers;

  GamepadProfile copyWith({
    Map<Enum, DS3Input>? mapping,
    StickSettings? leftStick,
    StickSettings? rightStick,
    TriggerSettings? triggers,
  }) => .new(
    mapping: mapping ?? this.mapping,
    leftStick: leftStick ?? this.leftStick,
    rightStick: rightStick ?? this.rightStick,
    triggers: triggers ?? this.triggers,
  );

  Map<String, dynamic> toJson() => {
    // With the type in the key: the triggers are both a button and an axis.
    'mapping': {
      for (final MapEntry(:key, :value) in mapping.entries) '$key': value.name,
    },
    'leftStick': leftStick.toJson(),
    'rightStick': rightStick.toJson(),
    'triggers': triggers.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is GamepadProfile &&
      mapEquals(mapping, other.mapping) &&
      leftStick == other.leftStick &&
      rightStick == other.rightStick &&
      triggers == other.triggers;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(mapping.values),
    leftStick,
    rightStick,
    triggers,
  );
}

Map<String, dynamic> _object(Object? json) =>
    json is Map ? json.cast<String, dynamic>() : const {};
