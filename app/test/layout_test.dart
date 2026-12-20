import 'dart:convert';

import 'package:auto_route/auto_route.dart';
import 'package:bridge_client/bridge_client.dart';
import 'package:droidshock3/app/app_router.dart';
import 'package:droidshock3/app/app_router.gr.dart';
import 'package:droidshock3/app/app_shell.dart';
import 'package:droidshock3/app/app_system_ui.dart';
import 'package:droidshock3/bridge/bridge_cubit.dart';
import 'package:droidshock3/common/common.dart';
import 'package:droidshock3/gamepad/gamepad_profile.dart';
import 'package:droidshock3/gamepad/gamepad_settings.dart';
import 'package:droidshock3/gamepad/gamepad_profiles_cubit.dart';
import 'package:droidshock3/gamepad/gamepad_selector_page.dart';
import 'package:droidshock3/gamepad/gamepad_settings_page.dart';
import 'package:droidshock3/gamepad/gamepads_cubit.dart';
import 'package:droidshock3/home/home_page.dart';
import 'package:droidshock3/home/widgets/inputs/inputs.dart';
import 'package:droidshock3/gamepad/widgets/trigger_preview.dart';
import 'package:flutter/services.dart';
import 'package:ds3_reports/ds3_reports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';
import 'package:provider/provider.dart';

import 'memory_storage.dart';

class _FakeGamepadsCubit extends Cubit<GamepadsState>
    with Loggable
    implements GamepadsCubit {
  _FakeGamepadsCubit(GamepadController? gamepad, GamepadProfilesCubit profiles)
    : super(
        GamepadsState(profiles)
          ..update([?gamepad])
          ..selected = gamepad,
      );

  @override
  void select(GamepadController gamepad) {}
}

class _Gamepad extends Fake implements GamepadController {
  @override
  String get id => '12';

  @override
  String get name => 'Wireless Controller with a very long name';

  @override
  Future<bool> stopRumble() async => true;
}

/// The real fonts: the tests' own is much wider.
Future<void> _loadFonts() async {
  final manifest = await rootBundle.loadString('FontManifest.json');
  for (final family in (jsonDecode(manifest) as List).cast<Map>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map>()) {
      loader.addFont(rootBundle.load(Uri.decodeFull(font['asset'] as String)));
    }
    await loader.load();
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const sensors = 'dev.fluttercommunity.plus/sensors';

  setUpAll(_loadFonts);

  setUp(() {
    for (final channel in ['$sensors/method', 'xyz.luan/gamepads']) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (_) async {
        return null;
      });
    }
    for (final sensor in ['accelerometer', 'gyroscope']) {
      messenger.setMockStreamHandler(
        EventChannel('$sensors/$sensor'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    }
  });

  Future<void> pumpHome(
    WidgetTester tester,
    Size size, {
    GamepadController? gamepad,
    Widget page = const HomePage(),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..display.size = size
      ..display.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) => BridgeCubit(BridgeProcess('/none')),
          ),
          BlocProvider(
            create: (context) => GamepadProfilesCubit(storage: MemoryStorage()),
          ),
          BlocProvider<GamepadsCubit>(
            create: (context) => _FakeGamepadsCubit(gamepad, context.read()),
          ),
        ],
        child: ShadApp(
          themeMode: .dark,
          darkTheme: darkTheme,
          home: ColoredBox(
            color: darkTheme.colorScheme.background,
            child: AppSystemUI(
              child: Provider<AppSize>.value(value: size, child: page),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  // Width, height, and the least a button may measure.
  const screens = {
    'small phone': (Size(360, 640), 30.0),
    'phone': (Size(412, 892), 48.0),
    'small tablet': (Size(600, 960), 64.0),
    'small tablet, landscape': (Size(960, 600), 64.0),
    'tablet': (Size(800, 1280), 72.0),
    'tablet, landscape': (Size(1280, 800), 72.0),
    '4:3 tablet': (Size(834, 1112), 72.0),
    '4:3 tablet, landscape': (Size(1112, 834), 72.0),
    'unfolded foldable': (Size(700, 800), 48.0),
    'half of a tablet': (Size(640, 800), 48.0),
    'short window': (Size(892, 412), 36.0),
  };
  for (final MapEntry(key: name, value: (size, least)) in screens.entries) {
    for (final gamepad in [null, _Gamepad()]) {
      testWidgets('fits a $name${gamepad == null ? '' : ', with a gamepad'}', (
        tester,
      ) async {
        // An overflow fails the test by itself.
        await pumpHome(tester, size, gamepad: gamepad);

        final pads = find.byWidgetPredicate(
          (w) =>
              w is DirectionButton ||
              w is TriangleButton ||
              w is CircleButton ||
              w is CrossButton ||
              w is SquareButton,
        );
        final others = find.byWidgetPredicate(
          (w) =>
              w is LButton ||
              w is RButton ||
              w is StartButton ||
              w is SelectButton ||
              w is PSButton,
        );
        expect(pads, findsNWidgets(8));
        expect(others, findsNWidgets(7));
        for (var i = 0; i < 8; i++) {
          final button = tester.getSize(pads.at(i));
          expect(button.shortestSide, inInclusiveRange(least, 80));
        }

        final rects = [
          for (final finder in [pads, others])
            for (var i = 0; i < finder.evaluate().length; i++)
              tester.getRect(finder.at(i)).deflate(.5),
        ];
        for (final (i, a) in rects.indexed) {
          expect((Offset.zero & size).expandToInclude(a), Offset.zero & size);
          for (final b in rects.skip(i + 1)) {
            expect(a.overlaps(b), isFalse, reason: '$a overlaps $b');
          }
        }
      });
    }
  }

  for (final MapEntry(key: name, value: (size, _)) in screens.entries) {
    for (final (page, button) in const [
      (GamepadSettingsPage(), 'Swap'),
      (GamepadSettingsPage(), 'Restore'),
      (GamepadSelectorPage(), 'Wireless Controller with a very long name'),
    ]) {
      testWidgets('$page fits a $name', (tester) async {
        await pumpHome(tester, size, gamepad: _Gamepad(), page: page);
        final rect = tester.getRect(find.text(button));
        expect((Offset.zero & size).expandToInclude(rect), Offset.zero & size);
      });
    }
  }

  Future<void> event(String type, String key) =>
      messenger.handlePlatformMessage(
        'xyz.luan/gamepads',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('onGamepadEvent', {
            'gamepadId': '12',
            'time': 0,
            'type': type,
            'key': key,
            'value': 1.0,
          }),
        ),
        null,
      );

  testWidgets('swaps and restores inputs', (tester) async {
    await pumpHome(
      tester,
      const Size(412, 892),
      gamepad: _Gamepad(),
      page: const GamepadSettingsPage(),
    );
    final gamepad = tester
        .element(find.byType(GamepadSettingsPage))
        .read<GamepadsCubit>()
        .state
        .selected!;
    gamepad.profile = gamepad.profile.copyWith(
      leftStick: const .new(deadZone: .2),
    );

    await event('button', 'KEYCODE_BUTTON_A');
    // Presses are debounced, in real time.
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 250)),
    );
    await event('button', 'KEYCODE_BUTTON_B');
    await tester.pumpAndSettle();
    expect(find.text('CROSS'), findsOne);
    expect(find.text('CIRCLE'), findsOne);

    await tester.tap(find.text('Swap'));
    await tester.pumpAndSettle();
    expect(gamepad.mapping[GamepadButton.a], DS3Input.circle);
    expect(gamepad.mapping[GamepadButton.b], DS3Input.cross);
    expect(find.text('?'), findsNWidgets(2));

    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(gamepad.mapping, defaultMapping);
    expect(gamepad.profile.leftStick.deadZone, .2);
  });

  testWidgets('changes and restores settings', (tester) async {
    await pumpHome(
      tester,
      const Size(412, 892),
      gamepad: _Gamepad(),
      page: const GamepadSettingsPage(),
    );
    final gamepad = tester
        .element(find.byType(GamepadSettingsPage))
        .read<GamepadsCubit>()
        .state
        .selected!;

    await tester.tap(find.text('L stick'));
    await tester.pumpAndSettle();
    Future<void> drag(Finder slider) => tester.dragFrom(
      tester.getCenter(slider) + const Offset(0, 18),
      const Offset(60, 0),
    );

    await drag(find.byType(ShadSlider).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invert Y'));
    await tester.pumpAndSettle();
    expect(gamepad.profile.leftStick.deadZone, greaterThan(0));
    expect(gamepad.profile.leftStick.invertY, isTrue);
    expect(gamepad.profile.rightStick, const StickSettings());

    await tester.tap(find.text('Triggers'));
    await tester.pumpAndSettle();
    await drag(find.byType(ShadSlider).last);
    await tester.pumpAndSettle();
    expect(gamepad.profile.triggers.outerDeadZone, greaterThan(0));
    expect(find.byType(ShadSlider), findsNWidgets(2));

    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(gamepad.profile, const GamepadProfile());
    expect(find.text('0%'), findsNWidgets(2));
  });

  testWidgets('animates the height of the sheet between tabs', (tester) async {
    await pumpHome(
      tester,
      const Size(412, 892),
      gamepad: _Gamepad(),
      page: const GamepadSettingsPage(),
    );
    double top() => tester.getTopLeft(find.text('Gamepad Settings')).dy;

    await tester.tap(find.text('L stick'));
    await tester.pumpAndSettle();
    final before = top();
    await tester.tap(find.text('Triggers'));
    await tester.pump();
    expect(top(), moreOrLessEquals(before, epsilon: 1));
    await tester.pump(const Duration(milliseconds: 60));
    final during = top();
    await tester.pumpAndSettle();
    expect(during, greaterThan(before));
    expect(during, lessThan(top()));
  });

  testWidgets('previews the triggers', (tester) async {
    await pumpHome(
      tester,
      const Size(412, 892),
      gamepad: _Gamepad(),
      page: const GamepadSettingsPage(),
    );
    await tester.tap(find.text('Triggers'));
    await tester.pumpAndSettle();
    final left = find
        .descendant(
          of: find.byType(TriggerPreview),
          matching: find.byType(CustomPaint),
        )
        .first;
    PaintPattern at(double x) => paints
      ..rrect()
      ..rrect()
      ..circle(x: x, y: 10)
      ..circle(x: x, y: 10);
    final width = tester.getSize(left).width;
    expect(left, at(10));

    await event('analog', 'AXIS_LTRIGGER');
    await tester.pumpAndSettle();
    expect(left, at(width - 10));
  });

  testWidgets('a tap outside a sheet closes it, not one inside', (
    tester,
  ) async {
    final router = AppRouter();
    tester.view
      ..physicalSize = const Size(412, 892)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) => BridgeCubit(BridgeProcess('/none')),
          ),
          BlocProvider(
            create: (context) => GamepadProfilesCubit(storage: MemoryStorage()),
          ),
          BlocProvider<GamepadsCubit>(
            create: (context) => _FakeGamepadsCubit(_Gamepad(), context.read()),
          ),
        ],
        child: ShadApp.router(
          theme: lightTheme,
          routerConfig: router.config(
            deepLinkBuilder: (_) => const DeepLink([AppShellRoute()]),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      // The home page is always animated: pumpAndSettle would time out.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    final title = find.descendant(
      of: find.byType(GamepadSettingsPage),
      matching: find.text('Gamepad Settings'),
    );
    await tester.tap(find.text('Gamepad Settings'));
    await settle();
    expect(title, findsOne);
    await tester.tap(title);
    await settle();
    expect(title, findsOne);
    await tester.tapAt(const Offset(200, 40));
    await settle();
    expect(title, findsNothing);
  });

  testWidgets('the knob of a stick follows the finger', (tester) async {
    await pumpHome(tester, const Size(412, 892));
    final knobs = find.descendant(
      of: find.byType(Joystick).first,
      matching: find.byType(Icon),
    );
    final center = tester.getCenter(find.byType(Joystick).first);
    final gesture = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(10, 5));
    await tester.pump();
    expect(knobs, findsOne);
    expect(
      tester.getCenter(knobs),
      offsetMoreOrLessEquals(center + const Offset(10, 5), epsilon: 1),
    );
    await gesture.up();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getCenter(knobs), offsetMoreOrLessEquals(center, epsilon: 1));
  });

  for (final (name, size, orientations) in [
    ('a phone stays in portrait', const Size(412, 892), 1),
    ('a tablet can rotate', const Size(1280, 800), 0),
  ]) {
    testWidgets(name, (tester) async {
      final calls = <List<Object?>>[];
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          calls.add(call.arguments as List<Object?>);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await pumpHome(tester, size);
      expect(calls.last, hasLength(orientations));
    });
  }
}
