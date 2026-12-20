import 'package:droidshock3/bridge/bridge_cubit.dart';
import 'package:droidshock3/common/common.dart';
import 'package:droidshock3/gamepad/gamepad_profiles_cubit.dart';
import 'package:droidshock3/gamepad/gamepads_cubit.dart';
import 'package:droidshock3/home/home_cubit.dart';
import 'package:ds3_reports/ds3_reports.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';

import 'memory_storage.dart';

/// Keeps the report the bridge would get.
class _FakeBridgeCubit extends Fake implements BridgeCubit {
  final InputReport report = .new();

  @override
  Stream<OutputReport> get outputReports => const Stream.empty();

  @override
  void emitReport([DS3Input? input, int? value]) {
    if (input != null && value != null) report.setInput(input, value);
  }

  @override
  void setAccel(int x, int y, int z) => report.setAccel(x: x, y: y, z: z);

  @override
  void setGyro(int z) => report.gyroZ = z;
}

class _FakeGamepadsCubit extends Cubit<GamepadsState>
    with Loggable
    implements GamepadsCubit {
  _FakeGamepadsCubit(GamepadProfilesCubit profiles)
    : super(GamepadsState(profiles));

  void plug(List<GamepadController> gamepads) {
    final next = state.clone..update(gamepads);
    emit(next..selected ??= next.firstOrNull);
  }

  @override
  void select(GamepadController gamepad) =>
      emit(state.clone..selected = gamepad);
}

class _FakeGamepad extends Fake implements GamepadController {
  _FakeGamepad(this.id);

  @override
  final String id;

  @override
  String get name => 'Gamepad $id';

  @override
  Future<bool> stopRumble() async => true;
}

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const sensors = 'dev.fluttercommunity.plus/sensors';

  late _FakeBridgeCubit bridge;
  late GamepadProfilesCubit profiles;
  late _FakeGamepadsCubit gamepads;
  late HomeCubit home;

  setUp(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('$sensors/method'),
      (_) async => null,
    );
    for (final sensor in ['accelerometer', 'gyroscope']) {
      messenger.setMockStreamHandler(
        EventChannel('$sensors/$sensor'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    }
    bridge = .new();
    profiles = .new(storage: MemoryStorage());
    gamepads = .new(profiles);
    home = HomeCubit(bridge: bridge, gamepads: gamepads);
  });

  tearDown(() async {
    await home.close();
    await gamepads.close();
    await profiles.close();
  });

  Future<void> event(String type, String key, double value) async {
    await messenger.handlePlatformMessage(
      'xyz.luan/gamepads',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('onGamepadEvent', {
          'gamepadId': '1',
          'time': 0,
          'type': type,
          'key': key,
          'value': value,
        }),
      ),
      null,
    );
    await pumpEventQueue();
  }

  test('forwards the gamepad, with up on a stick as 0', () async {
    gamepads.plug([_FakeGamepad('1')]);
    await pumpEventQueue();
    await event('button', 'KEYCODE_BUTTON_A', 1);
    await event('analog', 'AXIS_Y', 1);
    expect(bridge.report.isPressed(.cross), isTrue);
    expect(bridge.report.bytes[6], 0);
  });

  test("applies the gamepad's settings, to both axes of a stick", () async {
    gamepads.plug([_FakeGamepad('1')]);
    gamepads.state.selected!.profile = const .new(
      leftStick: .new(deadZone: .2, invertX: true),
      triggers: .new(deadZone: .3),
    );
    await pumpEventQueue();
    await event('analog', 'AXIS_X', .15);
    await event('analog', 'AXIS_Y', .1);
    expect(bridge.report.bytes, InputReport().bytes);

    await event('analog', 'AXIS_Y', .15);
    expect(bridge.report.bytes[5], lessThan(128));
    expect(bridge.report.bytes[6], lessThan(128));

    await event('analog', 'AXIS_X', 1);
    await event('analog', 'AXIS_Y', 0);
    expect(bridge.report.bytes.sublist(5, 7), [0, 128]);

    await event('analog', 'AXIS_LTRIGGER', .25);
    expect(bridge.report.isPressed(.l2), isFalse);
    await event('analog', 'AXIS_LTRIGGER', 1);
    expect(bridge.report.isPressed(.l2), isTrue);
  });

  test('reaches the corners, as a DS3 does', () async {
    gamepads.plug([_FakeGamepad('1')]);
    await pumpEventQueue();
    await event('analog', 'AXIS_X', -.7072);
    await event('analog', 'AXIS_Y', .7072);
    expect(bridge.report.bytes.sublist(5, 7), [0, 0]);

    // Gamepads that already go further than a circle.
    await event('analog', 'AXIS_X', .9);
    await event('analog', 'AXIS_Y', -.9);
    expect(bridge.report.bytes.sublist(5, 7), [255, 255]);

    // Straight moves stay the same.
    await event('analog', 'AXIS_X', .5);
    await event('analog', 'AXIS_Y', 0);
    expect(bridge.report.bytes.sublist(5, 7), [191, 128]);
  });

  test("a trigger's button doesn't override its pressure", () async {
    gamepads.plug([_FakeGamepad('1')]);
    await pumpEventQueue();
    await event('button', 'KEYCODE_BUTTON_R2', 1);
    expect(bridge.report.bytes[DS3Input.r2.analogByte], 255);
    await event('analog', 'AXIS_RTRIGGER', .5);
    await event('button', 'KEYCODE_BUTTON_R2', 1);
    expect(bridge.report.bytes[DS3Input.r2.analogByte], 128);
    await event('analog', 'AXIS_RTRIGGER', 0);
    expect(bridge.report.isPressed(.r2), isFalse);
  });

  test('releases what a gamepad holds when it disconnects', () async {
    gamepads.plug([_FakeGamepad('1')]);
    await pumpEventQueue();
    await event('button', 'KEYCODE_BUTTON_A', 1);
    await event('analog', 'AXIS_X', 1);
    expect(bridge.report.bytes, isNot(InputReport().bytes));

    gamepads.plug([]);
    await pumpEventQueue();
    expect(bridge.report.bytes, InputReport().bytes);
  });

  test('keeps held inputs when another gamepad connects', () async {
    final gamepad = _FakeGamepad('1');
    gamepads.plug([gamepad]);
    await pumpEventQueue();
    await event('button', 'KEYCODE_BUTTON_A', 1);
    gamepads.plug([gamepad, _FakeGamepad('2')]);
    await pumpEventQueue();
    expect(bridge.report.isPressed(.cross), isTrue);
  });

  test('centers the motion axes when motion is turned off', () {
    bridge
      ..setAccel(1, 2, 3)
      ..setGyro(4);
    home.toggleMotion();
    expect(bridge.report.bytes, InputReport().bytes);
  });
}
