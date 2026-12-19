/// Where the bridge lives on the device, with its process file and log.
const kBridgeDir = '/data/local/tmp/ds3_bridge';

/// The first line the bridge writes to stderr when it fails, for the app to
/// spot in its log.
const kBridgeFatalError = '--- Bridge encountered a fatal error ---';

/// A frame's operation: its first byte. Every frame, both ways, is
/// [frameLength] bytes: the op, then a [payloadLength]-byte payload.
enum Op {
  /// Client to bridge: the controller's input report.
  inputReport(0x01),

  /// Bridge to client: the host's output report.
  outputReport(0x10),

  /// Client to bridge: stop (no payload).
  shutdown(0xFF);

  const Op(this.byte);

  final int byte;

  static const frameLength = 1 + payloadLength;
  static const payloadLength = 48;

  /// The op of a frame from the client, or null if it isn't one.
  static Op? parseClientFrame(int byte) => _find([inputReport, shutdown], byte);

  /// The op of a frame from the bridge, or null if it isn't one.
  static Op? parseServerFrame(int byte) => _find([outputReport], byte);

  static Op? _find(List<Op> ops, int byte) {
    for (final Op op in ops) {
      if (op.byte == byte) return op;
    }
    return null;
  }
}
