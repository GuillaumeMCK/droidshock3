import 'dart:async';

import 'package:ds3_reports/ds3_reports.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gamepads/gamepads.dart' show GamepadController;
import 'package:sensors_plus/sensors_plus.dart';

import '/home/conversion.dart';
import '/bridge/bridge_cubit.dart';
import '/gamepad/gamepad_state.dart';
import '/gamepad/gamepads_cubit.dart';

const motionRate = Duration(milliseconds: 20);

final class HomeState {
  const HomeState({this.motionEnabled = true});

  final bool motionEnabled;

  HomeState copyWith({bool? motionEnabled}) =>
      HomeState(motionEnabled: motionEnabled ?? this.motionEnabled);
}

final class HomeCubit extends Cubit<HomeState> {
  HomeCubit({required this._bridge, required GamepadsCubit gamepads})
    : super(const HomeState()) {
    _subscribeGamepad(gamepads);
    _outputSub = _bridge.outputReports.listen(_onOutputReport);
    _subscribeAccel();
    _subscribeGyro();
  }

  final BridgeCubit _bridge;

  StreamSubscription<(DS3Input, double)>? _inputSub;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  StreamSubscription<GamepadsState>? _gamepadStateSub;
  StreamSubscription<OutputReport>? _outputSub;

  GamepadState? _selected;

  /// What [_selected] holds: released when it's gone, as it can't anymore.
  final Set<DS3Input> _held = {};

  GamepadController? get _gamepad => _selected?.gamepad;
  Rumble? _rumble;

  void _subscribeGamepad(GamepadsCubit gamepads) {
    _select(gamepads.state.selected);
    _gamepadStateSub = gamepads.stream.listen(
      (state) => _select(state.selected),
    );
  }

  void _select(GamepadState? selected) {
    if (identical(selected, _selected)) return;
    unawaited(_gamepad?.stopRumble());
    _inputSub?.cancel();
    _releaseInputs();
    _selected = selected;
    _rumble = null; // Applied again to the new gamepad on the next report.
    _inputSub = selected?.onEvent.listen(_onInput);
  }

  /// Applies the host's rumble to the gamepad when it changes: the bridge
  /// repeats reports, which would restart a short effect each time.
  void _onOutputReport(OutputReport report) {
    final gamepad = _gamepad;
    final rumble = report.rumble;
    if (gamepad == null || rumble == _rumble) return;
    _rumble = rumble;
    final (:low, :high, :duration) = rumble;
    if (low == 0 && high == 0) {
      unawaited(gamepad.stopRumble());
    } else {
      unawaited(
        gamepad.rumble(
          lowFrequency: low,
          highFrequency: high,
          duration: duration,
        ),
      );
    }
  }

  void _onInput((DS3Input, double) event) {
    final (input, value) = event;
    final byte = value.toDs3Input(input);
    if (byte == 0.0.toDs3Input(input)) {
      _held.remove(input);
    } else {
      _held.add(input);
    }
    _bridge.emitReport(input, byte);
  }

  void _releaseInputs() {
    for (final input in _held) {
      _bridge.emitReport(input, 0.0.toDs3Input(input));
    }
    _held.clear();
  }

  void toggleMotion() {
    final enabled = !state.motionEnabled;
    emit(state.copyWith(motionEnabled: enabled));
    if (enabled) {
      _subscribeAccel();
      _subscribeGyro();
    } else {
      _accelSub?.cancel();
      _gyroSub?.cancel();
      _bridge
        ..setAccel(
          InputReport.motionCenter,
          InputReport.motionCenter,
          InputReport.motionCenter,
        )
        ..setGyro(InputReport.motionCenter)
        ..emitReport();
    }
  }

  void _subscribeAccel() {
    _accelSub?.cancel();
    _accelSub = accelerometerEventStream(samplingPeriod: motionRate)
        .listen((event) {
          final AccelerometerEvent(:x, :y, :z) = event;
          _bridge
            // Its Z axis points down, the phone's up.
            ..setAccel(x.toDs3Accel, y.toDs3Accel, (-z).toDs3Accel)
            ..emitReport();
        });
  }

  void _subscribeGyro() {
    _gyroSub?.cancel();
    _gyroSub = gyroscopeEventStream(samplingPeriod: motionRate).listen((event) {
      final GyroscopeEvent(:z) = event;
      _bridge
        ..setGyro(z.toDs3Gyro)
        ..emitReport();
    });
  }

  @override
  Future<void> close() {
    unawaited(_gamepad?.stopRumble());
    _outputSub?.cancel();
    _gamepadStateSub?.cancel();
    _inputSub?.cancel();
    _releaseInputs();
    _accelSub?.cancel();
    _gyroSub?.cancel();
    return super.close();
  }
}
