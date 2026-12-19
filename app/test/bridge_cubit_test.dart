import 'dart:io';

import 'package:bridge_client/bridge_client.dart';
import 'package:bridge_protocol/bridge_protocol.dart';
import 'package:droidshock3/bridge/bridge_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands for root and the bridge it starts: listens, writes the process
/// file, and deletes it on the shutdown frame.
final class _FakeBridge {
  _FakeBridge(this.dir);

  final Directory dir;
  final List<Socket> clients = [];
  int starts = 0;

  File get _processFile => File('${dir.path}/process');

  Future<String> runAsRoot(String script) async {
    if (!script.contains('nohup')) fail('Unexpected script: $script');
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((client) {
      clients.add(client);
      final reader = FrameReader();
      client.listen((bytes) {
        for (final frame in reader.add(bytes)) {
          if (frame.op == Op.shutdown.byte) exit();
        }
      }, onError: (_) {});
    });
    _processFile.writeAsStringSync('${++starts}:${server.port}');
    return '';
  }

  void exit() {
    if (_processFile.existsSync()) _processFile.deleteSync();
    clients.last.destroy();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late _FakeBridge bridge;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('bridge_cubit_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    bridge = _FakeBridge(dir);
  });

  BridgeCubit cubitWith(Future<String> Function(String) runAsRoot) =>
      BridgeCubit(BridgeProcess(dir.path, runAsRoot: runAsRoot));

  test('setup completes with the error when root fails', () async {
    final cubit = cubitWith((_) async => throw Exception('denied'));
    await cubit.setup().timeout(const Duration(seconds: 5));
    expect(
      cubit.state,
      isA<BridgeError>()
          .having((s) => '${s.error}', 'error', contains('denied'))
          .having((s) => s.stackTrace, 'stackTrace', isNotNull),
    );
  });

  test('connect completes with the error when nothing listens', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    await server.close();
    final cubit = cubitWith((script) async {
      final process = File('${dir.path}/process');
      script.contains('nohup')
          ? process.writeAsStringSync('1:$port')
          : process.deleteSync();
      return '';
    });
    await cubit.setup();
    await cubit.connect();
    expect(cubit.state, isA<BridgeError>());
  });

  test('connects, shuts down, and starts again', () async {
    final cubit = cubitWith(bridge.runAsRoot);
    for (var start = 1; start <= 2; start++) {
      await cubit.setup();
      await cubit.connect();
      expect(cubit.state.type, BridgeStateEnum.connected);
      await cubit.shutdown();
      expect(cubit.state.type, BridgeStateEnum.none);
      expect(bridge.starts, start);
    }
  });

  test('reports the bridge going away, and can restart', () async {
    final cubit = cubitWith(bridge.runAsRoot);
    await cubit.setup();
    final connected = cubit.connect();
    await connected;
    cubit.emitReport(.cross, 255);

    final lost = cubit.stream.first;
    bridge.exit();
    expect(await lost.timeout(const Duration(seconds: 5)), isA<BridgeError>());

    await cubit.shutdown();
    await cubit.setup();
    await cubit.connect();
    expect(cubit.state.type, BridgeStateEnum.connected);
    await cubit.shutdown();
  });
}
