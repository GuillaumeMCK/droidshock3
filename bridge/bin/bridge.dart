import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bridge/bridge.dart';
import 'package:embed_annotation/embed_annotation.dart';
import 'package:utils/utils.dart';
import 'package:bridge_protocol/bridge_protocol.dart';

part 'bridge.g.dart';

/// usb_gadget's native library, built by scripts/build_bridge.dart.
@EmbedBinary('/assets/libusb_gadget_native.so', base64: true)
const String nativeLibraryBase64 = _$nativeLibraryBase64;

/// Where the library is written: scripts/build_bridge.dart maps usb_gadget's
/// code asset to it, as `_libraryOnDevice`. Keep them the same.
const kNativeLibraryPath = '$kBridgeDir/libusb_gadget_native.so';

const kProcessPath = '$kBridgeDir/process';

/// Usage: bridge [--process-path <path>] [--client-pid <pid>]
///
/// Stops a bridge left running, takes USB from Android, and writes
/// `<pid>:<port>` to the process file once listening. Stops on the client's
/// shutdown frame, once the client exits, on SIGTERM or SIGINT, or on a
/// fatal error; then gives USB back and deletes the process file.
void main(List<String> args) {
  final Completer<void> failed = .new();
  void fail(Object error, StackTrace stack) {
    stderr
      ..writeln(kBridgeFatalError)
      ..writeln('Error: $error')
      ..writeln('Stack trace:\n$stack');
    if (!failed.isCompleted) failed.complete();
  }

  runZonedGuarded(() async {
    try {
      await _run(args, failed.future);
    } catch (err, st) {
      fail(err, st);
    }
    await _exit(failed.isCompleted ? 1 : 0);
  }, fail); // An error in a callback (socket, gadget, timer) stops _run.
}

/// Runs the bridge until it stops, or [failed] completes.
Future<void> _run(List<String> args, Future<void> failed) async {
  final Map<String, String> options = _parseOptions(args);
  final File processFile = File(options['--process-path'] ?? kProcessPath);

  leaveProcessGroup();
  stdout.writeln('--- Device ---\n${await describeDevice()}\n---');
  await stopPreviousBridge(processFile);
  // Before Ds3Bridge.start: usb_gadget loads the library on first use.
  await _writeNativeLibrary();
  await mountConfigfs();

  // From here on, a signal has to give USB back: it stops the bridge once
  // started, rather than killing it halfway.
  final Completer<void> signaled = .new();
  for (final ProcessSignal signal in [ProcessSignal.sigterm, .sigint]) {
    signal.watch().listen((_) {
      stdout.writeln('Received $signal: shutting down');
      if (!signaled.isCompleted) signaled.complete();
    });
  }

  final String usbConfig = await androidUsbConfig();
  final List<BoundGadget> gadgets = androidGadgets();
  try {
    await takeUsb();
    final Ds3Bridge bridge = await Ds3Bridge.start(
      clientPid: int.tryParse(options['--client-pid'] ?? ''),
    );
    try {
      stdout.writeln('listening on 127.0.0.1:${bridge.port}');
      await _writeProcessFile(processFile, bridge.port);
      await Future.any([bridge.done, failed, signaled.future]);
    } finally {
      await bridge.close();
    }
  } finally {
    await giveUsbBack(usbConfig, gadgets);
    // Last: the app waits for it to go.
    if (processFile.existsSync()) await processFile.delete();
  }
}

/// `--name value` pairs.
Map<String, String> _parseOptions(List<String> args) => {
  for (int i = 0; i + 1 < args.length; i += 2) args[i]: args[i + 1],
};

/// Writes the embedded library to [kNativeLibraryPath]. It's loaded by root,
/// so it's made read-only for others before it gets its name.
Future<void> _writeNativeLibrary() async {
  final File partial = File('$kNativeLibraryPath.partial');
  await partial.parent.create(recursive: true);
  await partial.writeAsBytes(base64.decode(nativeLibraryBase64));
  await runCommand('chmod', ['0644', partial.path]);
  await partial.rename(kNativeLibraryPath);
}

/// Writes `<pid>:<port>`, renamed into place: the app reads it as soon as it
/// exists.
Future<void> _writeProcessFile(File processFile, int port) async {
  final File partial = File('${processFile.path}.partial');
  await partial.writeAsString('$pid:$port');
  await partial.rename(processFile.path);
}

/// usb_gadget's native bridge keeps ports open after the gadget is removed,
/// so the isolate would never end on its own. exit() doesn't wait for
/// pending output.
Future<Never> _exit(int code) async {
  await [stdout.flush(), stderr.flush()].wait;
  exit(code);
}
