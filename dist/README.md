# T651 Driver for macOS

This is an experimental user-space gesture translator for the Logitech T651. It requires macOS 13 or later and a Bluetooth-paired T651. The app bundle includes Apple Silicon (`arm64`) and Intel (`x86_64`) builds.

## Security notice

This app is ad-hoc signed and is **not** Developer ID signed or notarized by Apple. macOS may refuse to open it. Do not bypass macOS security warnings. A public release should be signed and notarized by the maintainer; until then, only use a copy you trust or build the source yourself.

## Install and start

1. Copy `T651Driver.app` to `~/Applications` or `/Applications`.
2. In **System Settings → Privacy & Security → Input Monitoring**, add `T651Driver.app` and enable its toggle.
3. In **System Settings → Privacy & Security → Accessibility**, add `T651Driver.app` and enable its toggle.
4. Start it from Finder, or run the command matching where you installed it:

   ```sh
   open -a "$HOME/Applications/T651Driver.app"
   # For an install in /Applications:
   open -a /Applications/T651Driver.app
   ```

The app runs in the background without opening a window. It does not configure automatic startup at login; launch it again after signing in if you want to use it.

## Gestures

- One-finger movement and tap-to-left-click
- Two quick one-finger taps for double-click
- Two-finger tap, or hold one finger and briefly tap another, for right-click
- Two-finger movement for scrolling (without momentum)
- Pinch for Accessibility Zoom, which magnifies the whole display

Enable **Accessibility → Zoom → Use keyboard shortcuts to zoom** for pinch zoom. This is not native, app-level Magic Trackpad zoom.

Three- and four-finger swipes are not currently available: the T651 report decoder reads at most two contacts. Three-/four-finger taps, rotation, pressure/Force Click, inertial scrolling, and native Apple trackpad events are also unsupported.

## Permissions and troubleshooting

Input Monitoring is needed to read the T651's raw touch reports. Accessibility is needed to post pointer, click, scroll, and keyboard events. Restart the app after changing either permission. If the driver cannot open the HID manager, check that the permission is enabled for **T651Driver.app** itself—not only for Terminal.

This package has not been validated on every T651 firmware or macOS version. Gesture recognition and Bluetooth behavior may vary by device.
