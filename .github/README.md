# Imouse Clicker · Always On

Both halves of the Magic Mouse start enabled at every launch, including login.
Tap the left half for a primary click and the right half for the context menu.
The two checked menu entries are read-only. Double-tap remains adjustable
during the current session and starts enabled.

## Hold and drag in 1.0.3

Rest one finger on either half for 0.45 seconds to hold that button down.
Move the mouse with the finger still touching it, then lift to release.
For example, hold on the left half over a window title bar to drag the window.
A resting finger can trigger a press even when you do not intend to drag.
While held, pointer movement from other devices can also drag.

For a regular click, lift within 0.35 seconds. Sliding your finger to scroll
before the hold starts cancels the gesture. A second finger cancels the
gesture until all fingers lift. Sleep, normal quit and detected disconnects
also release a held button.

## Build and install on Apple silicon

Install the Xcode Command Line Tools, then run these commands from the fork root.

```sh
./build-always-on.sh
open dist
```

Quit any running copy of Imouse Clicker. Keep the original app as a backup
and move the app from dist into Applications. Launch it and grant Accessibility
and Input Monitoring in System Settings → Privacy & Security. On newer macOS
versions the first permission may appear under System & App Protection Override.
Restart the app after granting access. The local build has its own bundle ID
and uses an ad hoc signature by default. Rebuilding can require fresh approval.

For automatic startup, select this copy under General → Login Items & Extensions.
Quit and reopen it to check both marks, then test each half on the desktop.
The app checks the Magic Mouse connection every two seconds and registers
for touch events again when the device returns. This build targets the Bluetooth
Magic Mouse 2 with product ID `0x0269`. It ignores the MacBook trackpad.

If macOS rejects clicks after an update, remove the old Always On entry in
System Settings → Privacy & Security → System & App Protection Override,
then add the updated app from Applications. Check Input Monitoring as well.

## How this fork works

The build script applies the startup changes in a temporary copy and uses
SwiftPM to locate the executable. The regular upstream build command still
builds the original behavior. The Always On variant uses MouseConnection.swift
to monitor the mouse through private multitouch APIs. It keeps touch data in
memory and skips the upstream diagnostic file logging.

See the [original documentation](../README.md) and
[upstream project](https://github.com/duongvanba/imouse-tap2click).
The upstream author reserves all rights. This fork provides local build
instructions and a build script. No modified binary is distributed here.
