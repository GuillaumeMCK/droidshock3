import 'dart:convert';

import 'package:bridge_client/bridge_client.dart';
import 'package:droidshock3/app/app_shell.dart';
import 'package:droidshock3/app/app_system_ui.dart';
import 'package:droidshock3/bridge/bridge_cubit.dart';
import 'package:droidshock3/common/common.dart';
import 'package:droidshock3/gamepad/gamepad_mapping_page.dart';
import 'package:droidshock3/gamepad/gamepad_selector_page.dart';
import 'package:droidshock3/gamepad/gamepads_cubit.dart';
import 'package:droidshock3/home/home_page.dart';
import 'package:droidshock3/home/widgets/inputs/inputs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';
import 'package:provider/provider.dart';

class _FakeGamepadsCubit extends Cubit<GamepadsState>
    with Loggable
    implements GamepadsCubit {
  _FakeGamepadsCubit(GamepadController? gamepad)
    : super(
        GamepadsState()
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
          BlocProvider<GamepadsCubit>(
            create: (context) => _FakeGamepadsCubit(gamepad),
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
      (GamepadRemapPage(), 'Swap'),
      (GamepadSelectorPage(), 'Wireless Controller with a very long name'),
    ]) {
      testWidgets('$page fits a $name', (tester) async {
        await pumpHome(tester, size, gamepad: _Gamepad(), page: page);
        final rect = tester.getRect(find.text(button));
        expect((Offset.zero & size).expandToInclude(rect), Offset.zero & size);
      });
    }
  }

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
