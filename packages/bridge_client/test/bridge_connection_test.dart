import 'dart:io';

import 'package:bridge_client/bridge_client.dart';
import 'package:bridge_protocol/bridge_protocol.dart';
import 'package:ds3_reports/ds3_reports.dart';
import 'package:test/test.dart';

void main() {
  late ServerSocket server;
  late BridgeConnection connection;
  late Socket bridge;

  setUp(() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final accepted = server.first;
    connection = await BridgeConnection.connect(server.port);
    bridge = await accepted;
  });

  tearDown(() => bridge.destroy());

  test('sends input, then the shutdown frame on close', () async {
    final received = bridge.expand((bytes) => bytes).toList();
    connection.input.setInput(.cross, 255);
    connection.send();
    await connection.close();

    final frames = FrameReader().add(await received);
    expect(frames.map((f) => f.op), [Op.inputReport.byte, Op.shutdown.byte]);
    expect(frames.first.payload, connection.input.bytes);
  });

  test('receives output reports', () async {
    final report = connection.outputReports.first;
    bridge.add(encodeFrame(.outputReport, OutputReport().bytes));
    expect((await report).ledStates, everyElement(isFalse));
  });

  test('completes done when the bridge goes, and ignores sends', () async {
    bridge.destroy();
    // However the socket reports it.
    await connection.done.then((_) {}, onError: (_) {});
    connection.send();
    await connection.close();
  });
}
