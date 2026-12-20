import 'dart:io';

import 'package:bridge_protocol/bridge_protocol.dart';
import 'package:ds3_gadget/ds3_gadget.dart';
import 'package:utils/utils.dart';

import 'configfs.dart';
import 'logger.dart';
import 'properties.dart';

/// Android's use of the phone's USB controller (adb, MTP...), to take it and
/// give it back as it was.
///
/// On most phones Android's init scripts manage its gadget, usually `g1`,
/// from `sys.usb.config`. On the others a USB gadget HAL does, and may ignore
/// that property.
final class AndroidUsb {
  AndroidUsb._(this._config, this._gadgets);

  /// Reads what to give back, once what a bridge that was killed left is
  /// repaired.
  static Future<AndroidUsb> read() async {
    await _attempt('remove the previous gadget', removeLeftoverDualshock3);
    await _attempt('restore its gadget', () async {
      if (await Gadget.restoreBorrowed(_backupPath())) {
        log.warn('Restored the gadget a previous bridge had borrowed');
      }
    });
    await _attempt('resume its init scripts', _resume);
    return ._(
      usbConfigToRestore(
        current: await getprop('sys.usb.config'),
        persistent: await getprop('persist.sys.usb.config'),
        adbEnabled: await _adbEnabled(),
      ),
      _boundGadgets(),
    );
  }

  /// The `sys.usb.config` to give back.
  final String _config;

  /// The gadgets that held a USB controller.
  final List<BoundGadget> _gadgets;

  /// Takes the USB controller. Even if it fails, [giveBack] must follow.
  Future<void> take() async {
    if (!await _setConfig('none', timeout: const Duration(seconds: 3))) {
      log.warn('Android did not follow sys.usb.config');
    }
    for (final BoundGadget gadget in _boundGadgets()) {
      log.info('Unbinding ${gadget.path} from ${gadget.udc}');
      unbindGadget(gadget);
    }
    log.info('Took USB from Android');
  }

  /// Binds [gadget] in place of Android's, for kernels that refuse another.
  /// Removing it gives Android's back; [giveBack] must still follow.
  Future<void> lendGadget(Gadget gadget) async {
    final String name = _gadgets.firstOrNull?.path.split('/').last ?? 'g1';
    log.info('Borrowing the gadget $name from Android');
    await _pause();
    await gadget.borrow(name, backup: _backupPath());
  }

  /// Gives USB back. Each way is tried only if the ones before left USB
  /// without a gadget, whether they failed or had no effect.
  Future<void> giveBack() async {
    await _attempt('resume its init scripts', _resume);
    await _attempt('restore sys.usb.config', () async {
      // Through none, as Android does: that clears the functions of the
      // config it may have set meanwhile, thinking USB was unplugged.
      await _setConfig('none', timeout: const Duration(seconds: 1));
      await _setConfig(_config, timeout: const Duration(seconds: 1));
    });
    if (_config == 'none') return;

    if (_boundGadgets().isEmpty) {
      await _attempt('bind its gadget again', () async {
        _gadgets.forEach(rebindGadget);
      });
    }
    if (_boundGadgets().isEmpty) {
      await _attempt('have its USB service set it up', _askService);
    }
    if (_boundGadgets().isEmpty) {
      log.error('Failed to give USB back to Android ($_config)');
    } else {
      log.info('Gave USB back to Android ($_config)');
    }
  }

  /// Has Android's USB service set the functions, which rebuilds the gadget.
  /// It adds adb on its own.
  Future<void> _askService() async {
    final String functions = _config
        .split(',')
        .where((String function) => function != 'adb')
        .join(',');
    await runCommand('svc', [
      'usb',
      'setFunctions',
      if (functions.isNotEmpty) functions,
    ]);
    await waitUntil(
      () => _boundGadgets().isNotEmpty,
      timeout: const Duration(seconds: 1),
    );
  }

  /// Runs [action], to [description] for Android. What follows must run even
  /// if it fails: that's only logged.
  static Future<void> _attempt(
    String description,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Exception catch (err, st) {
      log.error('Failed to $description:', err, st);
    }
  }

  /// Where the state of Android's gadget is kept while it's borrowed. Its
  /// name changes at each boot, which creates that gadget anew.
  static String _backupPath() {
    final String boot = File('/proc/sys/kernel/random/boot_id')
        .readAsStringSync()
        .trim();
    return '$kBridgeDir/gadget-$boot';
  }

  static List<BoundGadget> _boundGadgets() => boundGadgets(configfsPath());

  /// Sets `sys.usb.config`, and waits for Android to apply it, which it does
  /// asynchronously. Returns whether it did.
  static Future<bool> _setConfig(
    String config, {
    required Duration timeout,
  }) async {
    await setprop('sys.usb.config', config);
    return waitUntil(
      () async => await getprop('sys.usb.state') == config,
      timeout: timeout,
      interval: const Duration(milliseconds: 100),
    );
  }

  /// Added to `sys.usb.configfs`, an integer, to pause the init scripts.
  static const _pausedOffset = 1000;

  /// Stops the init scripts from changing Android's gadget. They do for a
  /// given `sys.usb.configfs` only, so that gets a value they don't know,
  /// which keeps the original: a bridge that is killed leaves it.
  static Future<void> _pause() async {
    final int? configfs = await _configfsProperty();
    if (configfs == null || configfs >= _pausedOffset) return;
    await setprop('sys.usb.configfs', '${configfs + _pausedOffset}');
  }

  static Future<void> _resume() async {
    final int? configfs = await _configfsProperty();
    if (configfs == null || configfs < _pausedOffset) return;
    // First: resuming applies sys.usb.config, which Android may have changed.
    await setprop('sys.usb.config', 'none');
    await setprop('sys.usb.configfs', '${configfs - _pausedOffset}');
  }

  /// Null on phones whose init scripts don't manage USB.
  static Future<int?> _configfsProperty() async =>
      int.tryParse(await getprop('sys.usb.configfs'));

  /// Whether USB debugging is on in Android's settings.
  static Future<bool> _adbEnabled() async {
    try {
      final String enabled = await runCommand('settings', [
        'get',
        'global',
        'adb_enabled',
      ]);
      return enabled.trim() == '1';
    } on CommandException catch (err, st) {
      log.error('Failed to read whether USB debugging is on:', err, st);
      return false;
    }
  }
}

/// The `sys.usb.config` to give USB back with: [current], unless a bridge
/// that was killed left it at `none`. Then it's [persistent], the one Android
/// boots with. Either may lack adb, so it's added if [adbEnabled].
String usbConfigToRestore({
  required String current,
  required String persistent,
  required bool adbEnabled,
}) {
  List<String> functions(String config) => [
    for (final String function in config.split(','))
      if (function.isNotEmpty && function != 'none') function,
  ];
  final List<String> live = functions(current);
  final List<String> restored = live.isEmpty ? functions(persistent) : live;
  if (adbEnabled && !restored.contains('adb')) restored.add('adb');
  return restored.isEmpty ? 'none' : restored.join(',');
}
