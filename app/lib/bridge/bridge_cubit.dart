import 'dart:async';
import 'dart:io';

import 'package:bridge_client/bridge_client.dart';
import 'package:ds3/ds3.dart';
import 'package:flutter/services.dart';

import '/bootstrap/bootstrap_cubit.dart';
import '/common/common.dart';

part 'bridge_state.dart';

/// The bridge's state for the UI: starts it, connects to it, and forwards
/// the controller's input and the host's output reports.
@lazySingleton
class BridgeCubit extends Cubit<BridgeState> with Loggable {
  BridgeCubit() : super(.none);

  final BridgeProcess process = .new(fTmpDir);

  BridgeConnection? _connection;
  StreamSubscription<OutputReport>? _connectionReports;
  int? _port;

  final StreamController<OutputReport> _outputReports = .broadcast();

  /// The host's output reports, across reconnections.
  Stream<OutputReport> get outputReports => _outputReports.stream;

  List<bool> get ledStates =>
      _connection?.output.ledStates ?? const [false, false, false, false];

  /// Sets [input] to [value], if given, and sends the controller's state.
  void emitReport([DS3Input? input, int? value]) {
    final BridgeConnection? connection = _connection;
    if (connection == null) {
      return log?.warn('Send input called when not connected');
    }
    if (input != null && value != null) connection.input.setInput(input, value);
    connection.send();
  }

  void setLeftStick(DS3Joystick value) =>
      _connection?.input.setLeftStick(value);

  void setRightStick(DS3Joystick value) =>
      _connection?.input.setRightStick(value);

  void setAccel(int x, int y, int z) =>
      _connection?.input.setAccel(x: x, y: y, z: z);

  void setGyro(int z) => _connection?.input.gyroZ = z;

  Future<void> setup() async => runZonedGuarded(() async {
    if (state.type case .setup || .ready || .connected) {
      return log?.warn('Setup already in progress or completed');
    }
    emit(.setup);
    final ByteData executable = await rootBundle.load(Assets.bridge);
    _port = await process.start(
      executable.buffer.asUint8List(),
      clientPid: pid,
    );
    emit(.ready);
  }, _onError);

  Future<void> connect() async => runZonedGuarded(() async {
    final int? port = _port;
    if (state.type != .ready || port == null) {
      return log?.warn('Connect called before setup');
    }
    final BridgeConnection connection = await BridgeConnection.connect(port);
    _connection = connection;
    _connectionReports = connection.outputReports.listen(_outputReports.add);
    unawaited(connection.done.then((_) {}, onError: _onError));
    log?.info('Connected to the bridge on port $port');
    emit(.connected(port));
  }, _onError);

  Future<void> shutdown() async => runZonedGuarded(() async {
    await _connectionReports?.cancel();
    _connectionReports = null;
    await _connection?.close();
    _connection = null;
    _port = null;
    await process.stop();
    emit(.none);
  }, _onError);

  Future<void> _onError(Object err, StackTrace st) async {
    emit(.error(err, st));
    await shutdown();
    emit(.closed(state));
  }

  @override
  Future<void> close() async {
    await shutdown();
    await _outputReports.close();
    emit(.closed(state));
    return super.close();
  }
}
