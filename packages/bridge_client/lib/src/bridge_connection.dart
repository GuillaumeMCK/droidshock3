import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bridge_protocol/bridge_protocol.dart';
import 'package:ds3_reports/ds3_reports.dart';

/// A connection to the bridge: sends it the controller's [input], and
/// receives the host's output reports.
final class BridgeConnection {
  BridgeConnection._(this._socket) {
    _socket.listen(_onData, onError: _finish, onDone: _finish);
    // Failed writes are reported here, not to the listener.
    unawaited(_socket.done.then((_) {}, onError: _finish));
  }

  static const connectTimeout = Duration(seconds: 5);

  static Future<BridgeConnection> connect(int port) async {
    final Socket socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      port,
      timeout: connectTimeout,
    );
    // Frames are small and latency-bound: don't let Nagle hold them.
    socket.setOption(.tcpNoDelay, true);
    return ._(socket);
  }

  /// The controller's state: [send] sends it.
  final InputReport input = .new();

  /// The host's last output report.
  final OutputReport output = .new();

  final Socket _socket;
  final FrameReader _reader = .new();
  final StreamController<OutputReport> _outputReports = .broadcast();
  final Completer<void> _done = .new();

  /// Since the last [input] sent, and the send waiting for its turn.
  final Stopwatch _sinceSend = .new();
  Timer? _pendingSend;

  /// Each output report the bridge forwards, changed or not, and the last
  /// one on connect.
  Stream<OutputReport> get outputReports => _outputReports.stream;

  /// Completes when the connection closes, with an error if it failed.
  Future<void> get done => _done.future;

  /// Sends [input], at most once per [kInputReportInterval], which is as
  /// often as the gadget reads it: sooner, its latest state is sent once the
  /// interval is over. Does nothing once closed.
  void send() {
    if (_finished || _pendingSend != null) return;
    final Duration wait = kInputReportInterval - _sinceSend.elapsed;
    if (!_sinceSend.isRunning || wait <= .zero) return _sendNow();
    _pendingSend = .new(wait, _sendNow);
  }

  /// Tells the bridge to stop, then closes the connection.
  Future<void> close() async {
    if (_finished) return;
    _pendingSend?.cancel();
    _socket.add(encodeFrame(.shutdown));
    await _socket.close();
  }

  void _sendNow() {
    _pendingSend = null;
    _sinceSend
      ..reset()
      ..start();
    _socket.add(encodeFrame(.inputReport, input.bytes));
  }

  void _onData(Uint8List bytes) {
    for (final (op: int byte, :Uint8List payload) in _reader.add(bytes)) {
      if (Op.parseServerFrame(byte) == .outputReport) {
        output.update(payload);
        _outputReports.add(output);
      }
    }
  }

  bool get _finished => _done.isCompleted;

  /// The bridge closed the connection, or it failed with [error].
  void _finish([Object? error, StackTrace? stack]) {
    if (_finished) return;
    _pendingSend?.cancel();
    _socket.destroy();
    unawaited(_outputReports.close());
    if (error == null) {
      _done.complete();
    } else {
      _done.completeError(error, stack);
    }
  }
}
