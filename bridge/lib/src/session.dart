import 'dart:io';
import 'dart:typed_data';

import 'package:bridge_protocol/bridge_protocol.dart';

import 'logger.dart';

typedef FrameHandler = void Function(Op op, Uint8List payload);

/// The connected client: hands [onFrame] the frames it sends, and calls
/// [onClose] once when it disconnects.
final class Session {
  Session(this._socket, {required this.onFrame, required this.onClose})
    : address = '${_socket.remoteAddress.address}:${_socket.remotePort}' {
    // Frames are small and latency-bound: don't let Nagle hold them.
    _socket
      ..setOption(.tcpNoDelay, true)
      ..listen(_onEvent, onError: _onError, onDone: close);
  }

  final String address;
  final FrameHandler onFrame;
  final void Function() onClose;

  final RawSocket _socket;
  final FrameReader _reader = .new();
  bool _closed = false;

  void send(Op op, List<int> payload) {
    if (!_closed) _socket.write(encodeFrame(op, payload));
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _socket.close();
    onClose();
  }

  void _onEvent(RawSocketEvent event) => switch (event) {
    .read => _onRead(_socket.read()),
    .readClosed || .closed => close(),
    _ => null,
  };

  void _onError(Object error, StackTrace stack) {
    log.error('Session $address failed:', error, stack);
    close();
  }

  /// Dispatches the frames received so far. Input reports are whole states,
  /// so of consecutive ones only the last is dispatched.
  void _onRead(Uint8List? bytes) {
    if (bytes == null) return;
    Uint8List? input;
    for (final (op: int byte, :Uint8List payload) in _reader.add(bytes)) {
      switch (Op.parseClientFrame(byte)) {
        case .inputReport:
          input = payload;
        case final Op op:
          if (input != null) onFrame(.inputReport, input);
          input = null;
          onFrame(op, payload);
        case null:
          log.warn('Unknown frame op $byte: skipped');
      }
    }
    if (input != null) onFrame(.inputReport, input);
  }
}
