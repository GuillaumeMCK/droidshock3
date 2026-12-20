import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bridge_protocol/bridge_protocol.dart';
import 'package:ds3_gadget/ds3_gadget.dart';

import 'android_usb.dart';
import 'logger.dart';
import 'session.dart';

/// The error of kernels that refuse a second gadget, though they have memory.
const _enomem = 12;

/// How often the bridge checks whether the client process is still alive.
const _clientCheckInterval = Duration(seconds: 1);

/// Bridges the DualShock 3 USB gadget and one client on a loopback TCP port:
/// the client's input reports go to the host, the host's output reports to
/// the client.
final class Ds3Bridge {
  Ds3Bridge._(this._server, this._gadget, this._ds3) {
    _server.listen(_onConnection, onDone: close);
    _ds3.onOutputReport = (_) => _sendOutputReport();
  }

  /// Binds the gadget to the USB controller and listens on a loopback port.
  /// It closes itself on the client's shutdown frame, or once [clientPid]
  /// exits, if given.
  ///
  /// If the kernel refuses another gadget, it uses the one of [android],
  /// which must have been taken.
  static Future<Ds3Bridge> start({
    required AndroidUsb android,
    int? clientPid,
  }) async {
    var (Gadget gadget, Dualshock3 ds3) = createDualshock3();
    RawServerSocket? server;
    try {
      server = await RawServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      try {
        await gadget.bind();
      } on GadgetException catch (err) {
        if (err.osError != _enomem) rethrow;
        log.warn('The kernel refuses another gadget');
        (gadget, ds3) = createDualshock3(); // Its functions are used once.
        await android.lendGadget(gadget);
      }
    } catch (_) {
      await server?.close();
      await gadget.remove();
      rethrow;
    }
    final Ds3Bridge bridge = ._(server, gadget, ds3);
    if (clientPid != null) bridge._watchClient(clientPid);
    return bridge;
  }

  final RawServerSocket _server;
  final Gadget _gadget;
  final Dualshock3 _ds3;

  Session? _session;
  Timer? _clientWatchdog;
  Future<void>? _closing;
  final Completer<void> _done = .new();

  int get port => _server.port;

  /// Closes the client, the server, then removes the gadget. Every call
  /// returns the same future, which completes once the gadget is removed.
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _clientWatchdog?.cancel();
    _ds3.onOutputReport = null;
    _session?.close();
    await _server.close();
    await _gadget.remove();
    _done.complete();
  }

  /// Completes once closed, whoever closed it.
  Future<void> get done => _done.future;

  void _onConnection(RawSocket socket) {
    if (_session case final Session session) {
      log.warn(
        'Rejected ${socket.remoteAddress.address}: '
        '${session.address} is connected',
      );
      socket.close();
      return;
    }
    final Session session = _session = Session(
      socket,
      onFrame: _onFrame,
      onClose: _onSessionClosed,
    );
    log.info('Client connected: ${session.address}');
    _sendOutputReport(); // The host's last one, LEDs included.
  }

  void _onSessionClosed() {
    log.info('Client disconnected: ${_session?.address}');
    _session = null;
  }

  void _onFrame(Op op, Uint8List payload) {
    switch (op) {
      case .inputReport:
        _ds3.input.update(payload);
      case .shutdown:
        unawaited(close());
      case .outputReport:
        log.warn('Unexpected output report from the client');
    }
  }

  /// Forwards the host's output report, rumble included, as it arrives.
  void _sendOutputReport() => _session?.send(.outputReport, _ds3.output.bytes);

  void _watchClient(int pid) {
    log.info('Watching client PID $pid');
    _clientWatchdog = .periodic(_clientCheckInterval, (_) {
      if (!Directory('/proc/$pid').existsSync()) unawaited(close());
    });
  }
}
