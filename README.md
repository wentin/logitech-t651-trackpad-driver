# Logitech T651 macOS gesture driver

This is an experimental user-space macOS gesture translator for the Logitech T651. It enables the T651's Logitech HID++ TouchpadRawXY feature, decodes its raw contact reports, and posts pointer, click, scroll, and keyboard events. It does **not** make macOS identify the device as an Apple Magic Trackpad, and its gestures will not appear as native trackpad gestures in System Settings.

## Prebuilt app

The universal app bundle for Apple Silicon and Intel Macs is in [`dist/T651Driver.app`](dist/T651Driver.app). Install and permission instructions are in [`dist/README.md`](dist/README.md). The bundle is ad-hoc signed and not notarized; it is an experimental build, not a public signed release.

## Build and run

Requires macOS 13 or later and the Swift toolchain:

```sh
swift test
swift run t651-driver
```

On newer macOS versions, grant permission under **System Settings → Privacy & Security → Device Control and Data Access**. On older versions, enable **Input Monitoring** and **Accessibility** separately. When running with `swift run`, grant access to your terminal app; for the bundled app or login item, grant it to **T651Driver.app**. The process does not open the T651 exclusively; native pointer movement and clicking stay active. Press Ctrl+C to stop a manually launched process. Restart the driver after changing permissions.

## Gesture compatibility audit

| Gesture | Status in this driver | Behavior and limitation |
| --- | --- | --- |
| One-finger pointer movement | Implemented | Synthesized from raw contact movement; physical tracking feel still needs device testing. |
| One-finger tap-to-click | Implemented | A short, stationary tap posts a left click. |
| Double-click | Implemented | Two quick stationary one-finger taps post a second left click marked with Quartz click state 2. |
| Two-finger tap | Implemented | A short, stationary two-contact tap posts a right click, including tapping a second finger while the first remains down. |
| Two-finger scroll | Implemented | Posts scroll events. It has no momentum/inertial phase. |
| Pinch | Implemented as a substitute | Sends Option-Command-Equal/Minus for Accessibility Zoom, magnifying the whole display rather than the app under the pointer. It is not Apple's native pinch-to-zoom event. |
| Three- or four-finger swipe | Not available through the current input path | The gesture engine has swipe mappings, but the T651 report decoder currently extracts at most two contacts, so these gestures cannot reach that code. |
| Three-/four-finger tap, rotation, pressure/force click, native momentum | Not implemented | The current driver does not decode or emit these behaviors. |
| Native Magic Trackpad gesture events | Not supported | This user-space translator cannot make macOS treat the T651 as an Apple trackpad. |

### Gesture demonstrations

Pinch spreads two contacts apart and sends the configured Accessibility Zoom shortcut:

<p align="center">
  <img src="docs/images/pinch-to-zoom.gif" alt="Animation showing two fingers spreading apart on a T651 to trigger system-wide Accessibility Zoom" width="640">
</p>

For right-click, keep the first finger on the pad, briefly touch with a second finger, then lift that second finger:

<p align="center">
  <img src="docs/images/two-finger-right-click.gif" alt="Animation showing one finger held on the T651 while a second finger taps and lifts to trigger right-click" width="640">
</p>

These are code-path capabilities, not a full hardware certification. The two-finger gestures require the T651 to deliver two active contacts and an empty-contact report on lift. Enable **Accessibility → Zoom → Use keyboard shortcuts to zoom** for pinch zoom. The driver also needs the permission shown as **Device Control and Data Access** on newer macOS versions, or separate Input Monitoring and Accessibility permissions on older versions.

## Device and protocol limits

The matcher uses Logitech vendor ID `0x046d` and T651 product ID `0xb00c`. The T651 exposes multitouch through Logitech HID++ feature `0x6100` rather than standard Digitizers contacts. The driver queries the feature, gets touchpad dimensions, then enables raw touch reports. If negotiation fails or two active contacts are never reported, paste the HID++ setup messages and report IDs from the console; firmware and Bluetooth behavior still need live-device validation.