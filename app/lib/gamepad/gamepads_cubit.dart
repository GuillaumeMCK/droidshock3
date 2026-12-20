import 'dart:async';

import 'package:gamepads/gamepads.dart';

import '/common/common.dart';
import 'gamepad_profiles_cubit.dart';
import 'gamepad_state.dart';

part 'gamepads_state.dart';

class GamepadsCubit extends Cubit<GamepadsState> with Loggable {
  GamepadsCubit(GamepadProfilesCubit profiles)
    : super(GamepadsState(profiles)) {
    _pollingTimer = .periodic(const Duration(seconds: 1), (_) async {
      final gamepads = await Gamepads.list();
      _onNewGamepads(gamepads);
    });
  }

  late Timer _pollingTimer;

  void _onNewGamepads(List<GamepadController> gamepads) {
    final newState = state.clone..update(gamepads);
    if (state == newState) return;
    log?.debug('Received gamepad update: [${gamepads.join(', ')}]');
    emit(newState..selected ??= newState.firstOrNull);
  }

  void select(GamepadController gamepad) {
    emit(state.clone..selected = gamepad);
  }

  @override
  Future<void> close() async {
    _pollingTimer.cancel();
    return super.close();
  }
}
