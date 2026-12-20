# Droidshock 3

![](https://img.shields.io/badge/Android%20arm64-rooted-blue?style=flat-square) [![release]](https://github.com/GuillaumeMCK/droidshock3/releases/latest)

[release]: https://img.shields.io/github/v/release/GuillaumeMCK/droidshock3?style=flat-square

Use a rooted Android phone as a DualShock 3 controller on your PS3: play with
the on-screen controls, or with a Bluetooth gamepad paired to the phone.

<img src="./showcase.jpg" alt="Droidshock 3" />

## Requirements

- An arm64 Android phone, rooted with [Magisk](https://github.com/topjohnwu/Magisk),
  [KernelSU](https://kernelsu.org) or [APatch](https://github.com/bmax121/APatch).
- A kernel with USB gadget support (configfs and FunctionFS). Most have it: see
  [Troubleshooting](#troubleshooting) to check.
- A USB data cable from the phone to the PS3.

## Get started

1. Download `droidshock3-…-arm64-v8a.apk` from the
   [latest release](https://github.com/GuillaumeMCK/droidshock3/releases/latest)
   and install it.
2. Open Droidshock 3, and allow it root access: in the prompt if there is one,
   or in your root manager.
3. Plug the phone into the PS3: it connects on its own, and the PS3 gives the
   controller a player number, which the LEDs at the top show.

## Controls

- **On-screen:** every DualShock 3 button, and both analog sticks: hold a
  stick to move it.
- **Bluetooth gamepad:** pair it in Android's Bluetooth settings, and the app
  picks it up; with more than one, it asks which to use. **Gamepad
  Settings** swaps any two buttons, and changes the sticks' dead zones, response
  and direction, and the triggers' dead zones, saved for each gamepad model. The
  PS3's rumble reaches the gamepad if it supports vibration over Bluetooth.
- **Motion:** the phone's motion sensors act as the controller's (Sixaxis).
  Turn them on or off with the rotation button.
- **Battery saver:** the leaf button turns the screen black. Double-tap to
  come back.

## Troubleshooting

**Nothing happens on the PS3:** check the cable carries data: some only charge.

**Does my phone have USB gadget support?** In a terminal app or `adb shell`:

```bash
ls /sys/class/udc                                   # should list a controller
zcat /proc/config.gz | grep -E 'CONFIG_USB_CONFIGFS(_F_FS)?='  # both =y
```

`/proc/config.gz` isn't on every phone: if it's missing, try the app.

## Reporting bugs

Open a [GitHub issue](https://github.com/GuillaumeMCK/droidshock3/issues/new/choose)
with the app's log: double-tap the USB icon at the bottom of the main screen,
then tap the copy button.

Developers: see [CONTRIBUTING.md](CONTRIBUTING.md).
