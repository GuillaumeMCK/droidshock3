// Builds the bridge for Android into app/assets/bridge, which the app ships:
// first usb_gadget's Rust library, which the bridge embeds, then the bridge.
// It needs a Dart SDK built for Android at this SDK's version: Dart doesn't
// cross-compile to Android yet.
//
// TODO: Once it does, build the bridge in a build hook (hook/build.dart)
// instead: Flutter runs it for the architecture of the APK, so the binary
// wouldn't have to be committed. To follow:
// - https://github.com/dart-lang/sdk/issues/28617: cross-compilation, Android
//   included.
// - https://github.com/dart-lang/sdk/issues/62327: the same for `dart build`,
//   merged for Linux targets only:
//   https://dart-review.googlesource.com/c/sdk/+/517743
// - https://github.com/dart-lang/sdk/issues/61374: `dart compile exe` with a
//   given runtime, which could be one built for Android.
//
// Usage: ANDROID_NDK_HOME=<ndk> \
//        DART_ANDROID_BUILD=<sdk>/out/ReleaseAndroidARM64 \
//          dart scripts/build_bridge.dart
//
// On macOS, the SDK's build is in xcodebuild/ rather than out/.
//
// The bridge is for the architecture of that SDK: arm64, or 32-bit ARM with
// ReleaseAndroidARM. 32-bit is untested, only there for your own builds:
// don't commit its app/assets/bridge, as releases are arm64.
//
// LOG_LEVEL sets the lowest level the bridge logs: 0 debug, 1 info
// (default), 3 warning, 4 error.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

final _root = File.fromUri(Platform.script).parent.parent.path;
final _out = '$_root/build/bridge';
const _library = 'libusb_gadget_native.so';

/// kNativeLibraryPath in bridge/bin/bridge.dart.
const _libraryOnDevice = '/data/local/tmp/ds3_bridge/$_library';

/// An architecture the bridge can be built for: its name for Dart, its Rust
/// target, and the prefix of its C compiler in the NDK.
enum _Arch {
  arm('arm', 'armv7-linux-androideabi', 'armv7a-linux-androideabi'),
  arm64('arm64', 'aarch64-linux-android', 'aarch64-linux-android');

  const _Arch(this.dart, this.rust, this.clang);

  /// The one [executable], an ELF file, is for.
  factory _Arch.of(File executable) {
    final header = executable.openSync();
    try {
      // e_machine, little-endian.
      return switch (header.readSync(20)) {
        [0x7F, 0x45, 0x4C, 0x46, ..., 0x28, 0x00] => arm,
        [0x7F, 0x45, 0x4C, 0x46, ..., 0xB7, 0x00] => arm64,
        _ => throw UnsupportedError('${executable.path}: not for ARM'),
      };
    } finally {
      header.closeSync();
    }
  }

  final String dart;
  final String rust;
  final String clang;
}

Future<void> main() async {
  final ndk = _env('ANDROID_NDK_HOME');
  final android = _env('DART_ANDROID_BUILD');
  final arch = _Arch.of(_runtime(android));
  stdout.writeln('Building the bridge for ${arch.dart}');
  Directory(_out).createSync(recursive: true);
  await _buildLibrary(ndk, arch);
  await _buildBridge(android, arch);
}

/// Builds usb_gadget's library into bridge/assets/.
Future<void> _buildLibrary(String ndk, _Arch arch) async {
  final host = Platform.isMacOS ? 'darwin' : 'linux';
  final tools = '$ndk/toolchains/llvm/prebuilt/$host-x86_64/bin';
  final linker = '$tools/${arch.clang}24-clang';
  final target = arch.rust.replaceAll('-', '_');
  final cargoTarget = 'CARGO_TARGET_${target.toUpperCase()}';
  final usbGadget = (await Isolate.resolvePackageUri(
    Uri.parse('package:usb_gadget/'),
  ))!;

  await _run(
    'cargo',
    ['build', '--release', '--target', arch.rust],
    dir: usbGadget.resolve('../rust').toFilePath(),
    environment: {
      'CC_$target': linker,
      'AR_$target': '$tools/llvm-ar',
      '${cargoTarget}_LINKER': linker,
      // Android 15 devices may use 16 KiB pages.
      '${cargoTarget}_RUSTFLAGS': '-C link-arg=-Wl,-z,max-page-size=16384',
      'CARGO_TARGET_DIR': '$_root/build/cargo',
    },
  );
  // Git ignores the library, so a fresh clone has no such directory.
  Directory('$_root/bridge/assets').createSync();
  await _run('$tools/llvm-strip', [
    '-o',
    '$_root/bridge/assets/$_library',
    '$_root/build/cargo/${arch.rust}/release/$_library',
  ]);
}

/// Builds the bridge, with the library embedded, into app/assets/bridge.
Future<void> _buildBridge(String android, _Arch arch) async {
  final sdk = File(Platform.resolvedExecutable).parent.parent.path;

  // Embeds the library in the bridge.
  await _run('dart', ['run', 'build_runner', 'build'], dir: '$_root/bridge');

  // Where usb_gadget finds its library on the device: what `dart build`
  // would write.
  File('$_out/native_assets.json').writeAsStringSync(
    jsonEncode({
      'format-version': [1, 0, 0],
      'native-assets': {
        'android_${arch.dart}': {
          'package:usb_gadget/src/rust/frb_generated.io.dart': [
            'absolute',
            _libraryOnDevice,
          ],
        },
      },
    }),
  );
  await _run('$sdk/bin/dartaotruntime', [
    '$sdk/bin/snapshots/gen_kernel_aot.dart.snapshot',
    '--platform=$sdk/lib/_internal/vm_platform_product.dill',
    '--aot',
    '--target-os=android',
    '-Ddart.vm.product=true',
    '-DLOG=true',
    '-DLOG_LEVEL=${Platform.environment['LOG_LEVEL'] ?? '1'}',
    '--native-assets=$_out/native_assets.json',
    '--packages=$_root/.dart_tool/package_config.json',
    '--output=$_out/bridge.dill',
    '$_root/bridge/bin/bridge.dart',
  ]);
  await _run(_genSnapshot(android), [
    '--snapshot-kind=app-aot-elf',
    // Some ARMv7 CPUs can't divide integers.
    if (arch == .arm) '--target-unknown-cpu',
    '--elf=$_out/bridge.aot',
    '$_out/bridge.dill',
  ]);

  // As `dart compile exe` writes it: the Android runtime padded to 64 KiB,
  // the snapshot, its offset (u64, little-endian), then a magic number.
  final runtime = _runtime(android).readAsBytesSync();
  final offset = (runtime.length + 0xFFFF) & ~0xFFFF;
  File('$_root/app/assets/bridge').writeAsBytesSync(
    (BytesBuilder()
          ..add(runtime)
          ..add(Uint8List(offset - runtime.length))
          ..add(File('$_out/bridge.aot').readAsBytesSync())
          ..add(
            (ByteData(8)..setUint64(0, offset, .little)).buffer.asUint8List(),
          )
          ..add([0xdc, 0xdc, 0xf6, 0xf6, 0, 0, 0, 0]))
        .takeBytes(),
  );
}

/// The runtime from the Dart SDK build in [android].
File _runtime(String android) => File('$android/dart-sdk/bin/dartaotruntime');

/// The compiler from the Dart SDK build in [android]: it runs on the machine
/// that built it, whose architecture names its directory: the 32-bit one for a
/// 32-bit target.
String _genSnapshot(String android) {
  final paths = [
    for (final host in ['clang_x64', 'clang_x86', 'clang_arm64'])
      '$android/$host/gen_snapshot_product',
  ];
  for (final path in paths) {
    if (File(path).existsSync()) return path;
  }
  stderr.writeln('No gen_snapshot_product: looked for ${paths.join(', ')}');
  exit(1);
}

String _env(String name) {
  if (Platform.environment[name] case final value?) return value;
  stderr.writeln('Set $name');
  exit(1);
}

/// Runs [executable], showing its output, and exits if it fails.
Future<void> _run(
  String executable,
  List<String> arguments, {
  String? dir,
  Map<String, String>? environment,
}) async {
  final process = await Process.start(
    executable,
    arguments,
    workingDirectory: dir ?? _root,
    environment: environment,
    mode: .inheritStdio,
  );
  final code = await process.exitCode;
  if (code != 0) exit(code);
}
