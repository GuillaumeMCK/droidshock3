import 'dart:math';

final class StickSettings {
  const StickSettings({
    this.deadZone = 0,
    this.outerDeadZone = 0,
    this.curve = 1,
    this.invertX = false,
    this.invertY = false,
  });

  factory StickSettings.fromJson(Map<String, dynamic> json) => .new(
    deadZone: _number(json['deadZone'], 0, maxDeadZone),
    outerDeadZone: _number(json['outerDeadZone'], 0, maxDeadZone),
    curve: _number(json['curve'], 1, maxCurve, min: minCurve),
    invertX: json['invertX'] == true,
    invertY: json['invertY'] == true,
  );

  static const maxDeadZone = .4;
  static const minCurve = .5;
  static const maxCurve = 3.0;

  final double deadZone;

  final double outerDeadZone;

  /// The exponent applied to the tilt: above 1, small moves are finer.
  final double curve;

  final bool invertX;
  final bool invertY;

  /// The dead zones are circles, so the direction stays the same.
  (double, double) apply(double x, double y) {
    final double tilt = sqrt(x * x + y * y);
    if (tilt <= deadZone) return (0, 0);

    double output = (tilt - deadZone) / (1 - deadZone - outerDeadZone);
    if (output < 1) {
      output = pow(output, curve).toDouble();
    } else {
      // In the corners, sticks go further than 1.
      output = min(output, max(1, tilt));
    }
    final double scale = output / tilt;
    return (
      (x * (invertX ? -scale : scale)).clamp(-1, 1),
      (y * (invertY ? -scale : scale)).clamp(-1, 1),
    );
  }

  StickSettings copyWith({
    double? deadZone,
    double? outerDeadZone,
    double? curve,
    bool? invertX,
    bool? invertY,
  }) => .new(
    deadZone: deadZone ?? this.deadZone,
    outerDeadZone: outerDeadZone ?? this.outerDeadZone,
    curve: curve ?? this.curve,
    invertX: invertX ?? this.invertX,
    invertY: invertY ?? this.invertY,
  );

  Map<String, dynamic> toJson() => {
    'deadZone': deadZone,
    'outerDeadZone': outerDeadZone,
    'curve': curve,
    'invertX': invertX,
    'invertY': invertY,
  };

  @override
  bool operator ==(Object other) =>
      other is StickSettings &&
      deadZone == other.deadZone &&
      outerDeadZone == other.outerDeadZone &&
      curve == other.curve &&
      invertX == other.invertX &&
      invertY == other.invertY;

  @override
  int get hashCode =>
      Object.hash(deadZone, outerDeadZone, curve, invertX, invertY);
}

final class TriggerSettings {
  const TriggerSettings({this.deadZone = 0, this.outerDeadZone = 0});

  factory TriggerSettings.fromJson(Map<String, dynamic> json) => .new(
    deadZone: _number(json['deadZone'], 0, maxDeadZone),
    outerDeadZone: _number(json['outerDeadZone'], 0, maxDeadZone),
  );

  static const maxDeadZone = .4;

  final double deadZone;

  final double outerDeadZone;

  double apply(double value) => value <= deadZone
      ? 0
      : ((value - deadZone) / (1 - deadZone - outerDeadZone)).clamp(0, 1);

  TriggerSettings copyWith({double? deadZone, double? outerDeadZone}) => .new(
    deadZone: deadZone ?? this.deadZone,
    outerDeadZone: outerDeadZone ?? this.outerDeadZone,
  );

  Map<String, dynamic> toJson() => {
    'deadZone': deadZone,
    'outerDeadZone': outerDeadZone,
  };

  @override
  bool operator ==(Object other) =>
      other is TriggerSettings &&
      deadZone == other.deadZone &&
      outerDeadZone == other.outerDeadZone;

  @override
  int get hashCode => Object.hash(deadZone, outerDeadZone);
}

double _number(Object? json, double fallback, double max, {double min = 0}) =>
    json is num ? json.toDouble().clamp(min, max) : fallback;
