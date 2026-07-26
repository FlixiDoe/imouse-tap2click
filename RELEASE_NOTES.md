# Imouse Clicker v1.0.2

All three tap options now start enabled whenever the app launches. The app also checks Accessibility permission at startup so a fresh installation can request access immediately.

## v1.0.1

This maintenance release improves tap reliability and responsiveness.

## Fixes

- Recognize a tap as soon as contact breaks instead of waiting until the finger leaves sensor range.
- Remove synchronous per-frame and per-HID-event file logging that could stall input processing.
- Isolate touch state per device and synchronize callback access.
- Remove the obsolete Quartz event tap that intercepted auxiliary mouse buttons.
- Use the new blue 3D mouse launcher icon.

## v1.0.0

First public release of Imouse Clicker for Apple silicon Macs.

## Features

- Left-side tap to primary click
- Right-side tap to context menu
- Optional double-tap to double-click
- Native macOS menu-bar controls
- Accessibility permission handling
- Single-instance protection

The app is signed with **Developer ID Application: Ba DUong** (Team ID `3LMA9TXC7Z`) and notarized by Apple.
