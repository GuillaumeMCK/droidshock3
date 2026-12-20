import 'package:hydrated_bloc/hydrated_bloc.dart';

import 'gamepad_profile.dart';

/// By gamepad name: their IDs change when they reconnect.
class GamepadProfilesCubit extends HydratedCubit<Map<String, GamepadProfile>> {
  GamepadProfilesCubit({super.storage}) : super(const {});

  GamepadProfile of(String name) => state[name] ?? const GamepadProfile();

  void save(String name, GamepadProfile profile) {
    if (profile != of(name)) emit({...state, name: profile});
  }

  @override
  String get storagePrefix => 'gamepad_profiles';

  @override
  Map<String, GamepadProfile> fromJson(Map<String, dynamic> json) => {
    for (final MapEntry(key: name, :value) in json.entries)
      if (value is Map) name: .fromJson(value.cast<String, dynamic>()),
  };

  @override
  Map<String, dynamic> toJson(Map<String, GamepadProfile> state) => {
    for (final MapEntry(key: name, value: profile) in state.entries)
      name: profile.toJson(),
  };
}
