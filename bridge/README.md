# bridge

A single-client TCP server that runs on-device, between the app and the
[`ds3_gadget`](../packages/ds3_gadget/README.md) USB gadget. It owns the gadget's whole lifecycle:
registration, UDC binding, HID report streaming, and teardown.

```
app (bridge_client)
        │  TCP · loopback
        ▼
   Ds3Bridge (bridge)
        │  FunctionFS / USB Gadget
        ▼
  Linux USB stack
        │  USB HID
        ▼
   Host (PS3 / PC)
```

## Protocol

Every message in both directions is a fixed **49-byte frame**: 1 opcode byte followed by
48 bytes of HID payload, defined in [`bridge_protocol`](../packages/bridge_protocol). Frames may
arrive split or merged in TCP reads: only complete ones are dispatched.

| Direction       | Opcode         | Value  | Meaning                                      |
|-----------------|----------------|--------|----------------------------------------------|
| Client → Server | `inputReport`  | `0x01` | DS3 input report — forwarded to the USB host |
| Client → Server | `shutdown`     | `0xFF` | Graceful shutdown (payload ignored)          |
| Server → Client | `outputReport` | `0x10` | DS3 output report — forwarded as it arrives  |

## Usage

Build it for Android with `scripts/build_bridge.dart`, then run it as root:

```bash
./bridge \
  --client-pid   12345 \        # shut down when this PID exits
  --process-path /tmp/ds3/proc  # where to write <pid>:<port>
```

The app only installs and starts it. On startup the bridge, logging each step:

1. Prints a device description (model, Android, kernel, root manager, SELinux,
   configfs/FunctionFS, USB controllers, gadgets, USB properties) for bug reports.
2. Stops a bridge left running by a previous start: SIGTERM, then SIGKILL.
3. Writes usb_gadget's native library, and mounts configfs if Android hasn't.
4. Repairs what a bridge that was killed left, then takes USB from Android: sets
   `sys.usb.config` to `none`, waits for `sys.usb.state` to follow, and unbinds Android's
   gadget if it still holds the USB controller, which a USB gadget HAL can cause.
5. Registers the DualShock 3 USB gadget, binds it to the default UDC, and listens on
   `127.0.0.1` at an ephemeral port. If the kernel refuses another gadget (`ENOMEM`), it
   borrows Android's: see [below](#borrowing-androids-gadget).
6. Writes `<pid>:<port>` to the process file so the app can find the port.

## CLI flags

| Flag                    | Default                              | Description                                                                            |
|-------------------------|--------------------------------------|----------------------------------------------------------------------------------------|
| `--process-path <path>` | `/data/local/tmp/ds3_bridge/process` | Path for the PID/port discovery file                                                   |
| `--client-pid <pid>`    | —                                    | Poll `/proc/<pid>` every second; shut down automatically when the client process exits |

## Shutdown

The bridge shuts down cleanly when any of the following occurs:

- The client sends a `shutdown` (`0xFF`) frame.
- The watched PID disappears from `/proc`.
- It receives SIGTERM or SIGINT.

A client disconnecting doesn't shut it down: another can connect.

On shutdown, in order: the watchdog is cancelled, the session is closed, the TCP server
is closed, the USB gadget is removed, USB is given back to Android, and the process file
is deleted. A fatal error releases it the same way before exiting.

USB goes back with the `sys.usb.config` Android was using (or, if it was `none`,
`persist.sys.usb.config`), with adb if USB debugging is on. If that leaves USB without a
gadget, Android's is bound again; failing that, `svc usb setFunctions` has Android rebuild
it.

## Borrowing Android's gadget

Android's 4.14 and 4.19 kernels can refuse a second gadget. The bridge then uses Android's,
and restores it on shutdown. Meanwhile `sys.usb.configfs` gets a value that Android's init
scripts don't know, so that they leave the gadget alone. If the bridge is killed, the next
one restores both: the gadget's state is kept in
`/data/local/tmp/ds3_bridge/gadget-<boot id>`.
