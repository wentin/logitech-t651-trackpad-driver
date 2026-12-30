# Logitech T651 macOS gesture driver

This is an experimental user-space macOS gesture translator for the Logitech T651. It enables the T651's Logitech HID++ TouchpadRawXY feature, decodes its raw contact reports, and posts pointer, click, scroll, and keyboard events. It does **not** make macOS identify the device as an Apple Magic Trackpad, and its gestures will not appear as native trackpad gestures in System Settings.

## Build and run

Requires macOS 13 or later and the Swift toolchain:

```sh
swift test
swift run t651-driver
```

When running with `swift run`, allow **Input Monitoring** and **Accessibility** for your terminal app. For the bundled app or login item, allow both permissions for **T651Driver.app**. The process does not open the T651 exclusively; native pointer movement and clicking stay active. Press Ctrl+C to stop a manually launched process. Restart the driver after changing permissions.

## Initial gesture mappings

- One-finger movement and short stationary tap-to-click: synthesized from raw touch reports.
- Two-finger movement is classified as either scrolling or pinching until the fingers lift; a pinch emits zoom only, without also scrolling. Pinch out/in uses system-wide Accessibility Zoom.
- Three-finger horizontal swipe: switch Spaces; vertical swipe: Mission Control/App Exposé.
- Four-finger horizontal swipe: switch Spaces; vertical swipe: Mission Control/App Exposé.

Pinch zoom uses macOS's Option-Command-Equal and Option-Command-Minus Accessibility Zoom shortcuts. Enable **Accessibility → Zoom → Use keyboard shortcuts to zoom** first. This magnifies the whole display, not just the page, and is not the native app-level Magic Trackpad pinch gesture. Space switching uses macOS's Control+Left/Right shortcuts, which must be enabled in Keyboard Shortcuts. These mappings are intentionally a first pass, not a claim of full Magic Trackpad parity.

## Device and protocol limits

The matcher uses Logitech vendor ID `0x046d` and T651 product ID `0xb00c`. The T651 exposes multitouch through Logitech HID++ feature `0x6100` rather than standard Digitizers contacts. The driver queries the feature, gets touchpad dimensions, then enables raw touch reports. If negotiation fails or two active contacts are never reported, paste the HID++ setup messages and report IDs from the console; firmware and Bluetooth behavior still need live-device validation.