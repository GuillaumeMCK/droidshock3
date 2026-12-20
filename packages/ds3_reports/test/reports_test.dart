import 'package:ds3_reports/ds3_reports.dart';
import 'package:test/test.dart';

void main() {
  group('InputReport', () {
    test('starts centered and still', () {
      final bytes = InputReport().bytes;
      expect(bytes, hasLength(48));
      expect(bytes.sublist(5, 9), [128, 128, 128, 128]);
      expect(bytes.sublist(40), [2, 0, 2, 0, 2, 0, 2, 0]); // 512
    });

    test('presses and releases a button with its pressure', () {
      final report = InputReport()..setInput(.cross, 180);
      expect(report.isPressed(.cross), isTrue);
      expect(report.bytes[2], 1 << 6);
      expect(report.bytes[23], 180);

      report.setInput(.cross, 0);
      expect(report.isPressed(.cross), isFalse);
      expect(report.bytes[23], 0);
    });

    test('clamps stick axes', () {
      final report = InputReport()..setInput(.leftStickY, 300);
      expect(report.bytes[6], 255);
    });
  });

  group('OutputReport', () {
    test('reads rumble and LEDs', () {
      final report = OutputReport()
        ..update([0, 10, 1, 20, 255, 0, 0, 0, 0, 1 << 2]);
      expect(report.rumble, (
        low: 1.0,
        high: 1.0,
        duration: const Duration(milliseconds: 200),
      ));
      expect(report.ledStates, [false, true, false, false]);
    });

    test('zeroes what a shorter report leaves out', () {
      final report = OutputReport()
        ..update(List.filled(48, 0xFF))
        ..update([0]);
      expect(report.bytes, everyElement(0));
    });

    test('rejects empty and oversized reports', () {
      expect(() => OutputReport().update([]), throwsArgumentError);
      expect(
        () => OutputReport().update(List.filled(49, 0)),
        throwsArgumentError,
      );
    });
  });
}
