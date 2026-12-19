import 'package:utils/utils.dart';

/// The Android system property [name], empty if it isn't set.
Future<String> getprop(String name) async =>
    (await runCommand('getprop', [name])).trim();

Future<void> setprop(String name, String value) =>
    runCommand('setprop', [name, value]);
