import 'package:bridge/bridge.dart';
import 'package:test/test.dart';

void main() {
  for (final (current, persistent, adbEnabled, expected) in [
    // What Android was using, not what it boots with.
    ('mtp,adb', 'none', true, 'mtp,adb'),
    ('adb', 'mtp', true, 'adb'),
    ('mtp', 'adb', false, 'mtp'),
    // Left at none by a bridge that was killed.
    ('none', 'mtp,adb', true, 'mtp,adb'),
    ('', 'mtp', false, 'mtp'),
    // adb is missing though USB debugging is on.
    ('midi', 'midi', true, 'midi,adb'),
    ('none', 'none', true, 'adb'),
    ('none', '', false, 'none'),
  ]) {
    test('restores "$expected" from "$current", "$persistent", '
        'USB debugging ${adbEnabled ? 'on' : 'off'}', () {
      expect(
        usbConfigToRestore(
          current: current,
          persistent: persistent,
          adbEnabled: adbEnabled,
        ),
        expected,
      );
    });
  }
}
