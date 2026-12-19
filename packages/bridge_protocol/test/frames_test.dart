import 'package:bridge_protocol/bridge_protocol.dart';
import 'package:test/test.dart';

void main() {
  test('encodes the op and zero-pads the payload', () {
    final frame = encodeFrame(.outputReport, [1, 2]);
    expect(frame, hasLength(Op.frameLength));
    expect(frame.take(4), [0x10, 1, 2, 0]);
  });

  test('reassembles frames split anywhere', () {
    final bytes = [
      ...encodeFrame(.inputReport, [1]),
      ...encodeFrame(.shutdown),
    ];
    for (var split = 0; split <= bytes.length; split++) {
      final reader = FrameReader();
      final frames = [
        ...reader.add(bytes.sublist(0, split)),
        ...reader.add(bytes.sublist(split)),
      ];
      expect(frames.map((f) => f.op), [0x01, 0xFF], reason: 'split at $split');
      expect(frames.first.payload, hasLength(Op.payloadLength));
      expect(frames.first.payload.first, 1);
    }
  });

  test('parses only the ops of each side', () {
    expect(Op.parseClientFrame(0x01), Op.inputReport);
    expect(Op.parseClientFrame(0x10), isNull);
    expect(Op.parseServerFrame(0x10), Op.outputReport);
    expect(Op.parseServerFrame(0xFF), isNull);
  });
}
