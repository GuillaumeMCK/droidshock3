# Contributing

Contributions are welcome: fork the repository and open a pull request.
Keep to the existing code style; `flutter analyze`, `dart format` and the tests
(`flutter test` in `app/`, `dart test` in the packages that have some) must pass.

## How it works

The app can't drive USB itself: emulating a USB device needs root, and Android
needs to let go of the USB controller first. So the app starts a small root
daemon, the **bridge**, and talks to it over a loopback TCP socket.

```
 Bluetooth gamepad ─┐
 On-screen controls ┴► app ──── TCP · loopback ────► bridge (root daemon)
                       ▲                               │ ds3_gadget: DS3 USB gadget
                       │   output reports (LEDs,       │ ConfigFS / FunctionFS
                       └── rumble), from the host      ▼
                                                     PS3 (USB host)
```

1. The app installs the bridge (`app/assets/bridge`) and starts it with `su`.
2. The bridge stops a bridge left running, takes USB from Android, registers a
   DualShock 3 gadget, and writes `<pid>:<port>` to a process file.
3. The app connects. Both ways, every message is a 49-byte frame: an op byte,
   then a 48-byte report (`packages/bridge_protocol`).
4. On the app's shutdown frame, when the app exits, or on SIGTERM, the bridge
   removes the gadget, gives USB back, and deletes the process file.

The bridge logs each step, starting with a description of the device: the app
shows that log (double-tap the USB icon), and bug reports ask for it.

## Layout

| Path                        | What                                                                               | Depends on                                |
|-----------------------------|------------------------------------------------------------------------------------|-------------------------------------------|
| `app/`                      | The Flutter app                                                                    | `bridge_client`, `ds3_reports`, `utils`   |
| `bridge/`                   | The bridge daemon                                                                  | `ds3_gadget`, `bridge_protocol`, `utils`  |
| `packages/bridge_client/`   | The app's side of the bridge: starts it as root, connects                          | `bridge_protocol`, `ds3_reports`, `utils` |
| `packages/bridge_protocol/` | The app ↔ bridge wire protocol: ops, frames                                        |                                           |
| `packages/ds3_gadget/`      | DualShock 3 USB emulation over FunctionFS: [README](packages/ds3_gadget/README.md) | `ds3_reports`, `utils`, `usb_gadget`      |
| `packages/ds3_reports/`     | DualShock 3 input and output reports                                               |                                           |
| `packages/utils/`           | Logging, running commands, waiting, byte helpers                                   |                                           |
| `scripts/`                  | The bridge's build script, in Dart: see [Building](#building)                      |                                           |

Only the bridge pulls in `usb_gadget` and its Rust library: the app never
builds them.

## Building

Requirements: Flutter (see `FLUTTER_VERSION` in
[the CI](.github/workflows/build.yml)), Rust with the `aarch64-linux-android`
target, and the Android NDK.

The bridge runs on Android, which `dart build` doesn't target yet
([dart-lang/sdk#28617](https://github.com/dart-lang/sdk/issues/28617)), so it's
built from a Dart SDK built for Android, at the same version as yours. Once, in
a [Dart SDK checkout](https://github.com/dart-lang/sdk/wiki/Building) whose
`.gclient` has `target_os = ["android"]` and, in `custom_vars`,
`"download_android_deps": True`:

```bash
tools/build.py --mode=release --arch=arm64 --os=android create_sdk
```

Then, here:

```bash
ANDROID_NDK_HOME=<ndk> \
DART_ANDROID_BUILD=<sdk>/out/ReleaseAndroidARM64 \
  dart scripts/build_bridge.dart
cd app
flutter build apk --release --target-platform=android-arm64
adb install build/app/outputs/flutter-apk/app-release.apk
```

On macOS, the SDK's build is in `xcodebuild/` rather than `out/`.

`build_bridge.dart` writes `app/assets/bridge`: commit it with the bridge
changes. `LOG_LEVEL=0` makes the bridge log every report.

## Dev boards

On a Linux board with a USB device port, the `ds3_gadget` example drives the
emulated controller from the terminal. Most boards need external power: the
PS3 supplies only 100 mA until it enumerates the device.

Run it on the board, which needs Dart and Rust (`usb_gadget`'s build hook
builds its native library):

```bash
cd packages/ds3_gadget
sudo dart run bin/ds3_gadget.dart
```

## Releases

Pushing a `v<version>` tag, matching `version` in `app/pubspec.yaml`, builds a
signed APK and publishes a GitHub release. Signing uses the
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and
`ANDROID_KEY_PASSWORD` secrets.

## Ideas

- Persistent remapping: mappings reset when the app restarts.
- Localization.
- The DualShock 3 Bluetooth protocol.
