import 'dart:async';
import 'dart:io';

import 'package:bridge_client/bridge_client.dart';
import 'package:ds3_reports/ds3_reports.dart';
import 'package:flutter/services.dart';

import '/common/common.dart';

part 'bridge_state.dart';

/// The bridge's state for the UI: starts it, connects to it, and forwards
/// the controller's input and the host's output reports.
class BridgeCubit extends Cubit<BridgeState> with Loggable {
  BridgeCubit(this.process) : super(.none);

  final BridgeProcess process;

  BridgeConnection? _connection;
  StreamSubscription<OutputReport>? _connectionReports;
  int? _port;
  Future<void>? _stopping;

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

  /// Starts the bridge. If it fails, the state is a [BridgeError].
  Future<void> setup() => _guard(() async {
    if (state.type case .setup || .ready || .connected) {
      return log?.warn('Setup already in progress or completed');
    }
    emit(.setup);
    final ByteData executable = await rootBundle.load('assets/bridge');
    _port = await process.start(
      executable.buffer.asUint8List(),
      clientPid: pid,
    );
    emit(.ready);
  });

  /// Connects to the bridge. If it fails, the state is a [BridgeError].
  Future<void> connect() => _guard(() async {
    final int? port = _port;
    if (state.type != .ready || port == null) {
      return log?.warn('Connect called before setup');
    }
    final BridgeConnection connection = await BridgeConnection.connect(port);
    _connection = connection;
    _connectionReports = connection.outputReports.listen(_outputReports.add);
    unawaited(
      connection.done.then(
        (_) => _onConnectionLost(
          connection,
          Exception('The bridge closed the connection'),
          StackTrace.current,
        ),
        onError: (Object err, StackTrace st) =>
            _onConnectionLost(connection, err, st),
      ),
    );
    log?.info('Connected to the bridge on port $port');
    emit(.connected);
  });

  /// Stops the bridge. If it can't be, the state is a [BridgeError].
  Future<void> shutdown() async {
    try {
      await _stop();
      emit(.none);
    } catch (err, st) {
      log?.error('Failed to stop the bridge', err, st);
      emit(.error(err, st));
    }
  }

  /// Runs [action]: if it fails, stops the bridge and emits the error.
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (err, st) {
      await _fail(err, st);
    }
  }

  Future<void> _fail(Object err, StackTrace st) async {
    log?.error('The bridge failed', err, st);
    if (isClosed) return;
    emit(.error(err, st));
    try {
      await _stop();
    } catch (err, st) {
      log?.error('Failed to stop the bridge', err, st);
    }
  }

  /// [connection] ended. Expected if [_stop] closed it: it's no longer the
  /// current one then.
  Future<void> _onConnectionLost(
    BridgeConnection connection,
    Object err,
    StackTrace st,
  ) async {
    if (identical(connection, _connection)) await _fail(err, st);
  }

  /// Calls made while stopping share the same stop: a late one would
  /// otherwise stop the bridge started since.
  Future<void> _stop() =>
      _stopping ??= _stopNow().whenComplete(() => _stopping = null);

  Future<void> _stopNow() async {
    final BridgeConnection? connection = _connection;
    _connection = null;
    _port = null;
    await _connectionReports?.cancel();
    _connectionReports = null;
    try {
      await connection?.close();
    } catch (err, st) {
      // The process is stopped without it.
      log?.warn('Failed to close the connection', err, st);
    }
    await process.stop();
  }

  @override
  Future<void> close() async {
    await shutdown();
    await _outputReports.close();
    return super.close();
  }
}
