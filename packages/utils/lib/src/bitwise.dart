import 'dart:typed_data';

extension IntBits on int {
  /// The byte at [position] (0 is the least significant).
  int byte(int position) => (this >> (position * 8)) & 0xFF;

  /// The [length] low bytes, in [endian] order.
  Uint8List toBytes(int length, [Endian endian = .big]) => .fromList([
    for (int i = 0; i < length; i++) byte(endian == .big ? length - 1 - i : i),
  ]);
}
