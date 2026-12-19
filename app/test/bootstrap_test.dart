import 'dart:async';

import 'package:droidshock3/bootstrap/bootstrap_cubit.dart';
import 'package:droidshock3/bootstrap/bootstrap_page.dart';
import 'package:droidshock3/bridge/bridge_cubit.dart';
import 'package:droidshock3/common/common.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBridge extends Fake implements BridgeCubit {
  _FakeBridge({this.error});

  final Object? error;
  int setups = 0;

  @override
  BridgeState state = .none;

  @override
  Future<void> setup() async {
    setups++;
    state = error == null ? .ready : .error(error!);
  }

  @override
  Future<void> connect() async {
    if (state.type == .ready) state = .connected;
  }
}

void main() {
  test('waits for root, then starts the bridge', () async {
    var root = false;
    final bridge = _FakeBridge();
    final cubit = BootstrapCubit(bridge, hasRoot: () async => root);

    await cubit.checkRoot();
    expect(cubit.state, isA<BootstrapNeedsRoot>());
    expect(bridge.setups, 0);

    root = true;
    await cubit.checkRoot();
    expect(cubit.state, isA<BootstrapLoaded>());
  });

  test('a hung check neither blocks the next one nor starts twice', () async {
    final hung = Completer<bool>();
    final checks = [hung.future, Future.value(true)];
    final bridge = _FakeBridge();
    final cubit = BootstrapCubit(bridge, hasRoot: () => checks.removeAt(0));

    final first = cubit.checkRoot();
    await cubit.checkRoot();
    expect(cubit.state, isA<BootstrapLoaded>());

    hung.complete(true);
    await first;
    expect(bridge.setups, 1);
  });

  test('ends on the bridge error', () async {
    final cubit = BootstrapCubit(
      _FakeBridge(error: 'no gadget'),
      hasRoot: () async => true,
    );
    await cubit.checkRoot();
    expect(
      cubit.state,
      isA<BootstrapError>().having((s) => s.error, 'error', 'no gadget'),
    );
  });

  testWidgets('says how to allow root, and checks again', (tester) async {
    var checks = 0;
    final cubit = BootstrapCubit(
      _FakeBridge(),
      hasRoot: () async => ++checks == 3,
    );
    await tester.pumpWidget(
      ShadApp(
        theme: lightTheme,
        home: BlocProvider.value(value: cubit, child: const BootstrapPage()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.textContaining('root manager'), findsOneWidget);

    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(checks, 1);

    // Off to the root manager and back, twice.
    for (var i = 0; i < 2; i++) {
      for (final state in <AppLifecycleState>[
        .inactive, .hidden, .paused, .hidden, .inactive, .resumed, //
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }
    expect(checks, 3);
    expect(cubit.state, isA<BootstrapLoaded>());
    expect(find.textContaining('root manager'), findsNothing);
  });
}
