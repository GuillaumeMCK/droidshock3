import 'dart:typed_data';

import 'protocol.dart';

/// A frame as received: its op byte, which [Op.parseClientFrame] or
/// [Op.parseServerFrame] names, and its payload.
typedef Frame = ({int op, Uint8List payload});

/// [op] and its [payload], as sent: a shorter payload is zero-padded.
Uint8List encodeFrame(Op op, [List<int> payload = const []]) =>
    Uint8List(Op.frameLength)
      ..[0] = op.byte
      ..setAll(1, payload);

/// Splits the bytes a socket delivers, in chunks of any size, into frames.
final class FrameReader {
  final List<int> _pending = [];

  /// The frames that [bytes] completes. A partial frame waits for the next
  /// call.
  List<Frame> add(List<int> bytes) {
    _pending.addAll(bytes);
    final int complete = _pending.length - _pending.length % Op.frameLength;
    final List<Frame> frames = [
      for (int offset = 0; offset < complete; offset += Op.frameLength)
        (
          op: _pending[offset],
          payload: .fromList(
            _pending.sublist(offset + 1, offset + Op.frameLength),
          ),
        ),
    ];
    _pending.removeRange(0, complete);
    return frames;
  }
}
