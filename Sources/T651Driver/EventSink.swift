import ApplicationServices
import CoreGraphics
import Foundation

final class EventSink {
    private var warnedMissingAccessibility = false

    func perform(_ action: GestureAction) {
        guard AXIsProcessTrusted() else {
            if !warnedMissingAccessibility {
                warnedMissingAccessibility = true
                fputs(
                    "Gesture recognized, but macOS blocked the shortcut. Grant T651Driver.app access under " +
                    "System Settings > Privacy & Security > Device Control and Data Access, or enable " +
                    "Accessibility separately on older macOS, then restart the driver.\n",
                    stderr
                )
            }
            return
        }

        switch action {
        case .pointer(let dx, let dy):
            movePointer(dx: dx, dy: dy)
        case .click:
            click(button: .left, downType: .leftMouseDown, upType: .leftMouseUp, clickState: 1)
        case .doubleClick:
            click(button: .left, downType: .leftMouseDown, upType: .leftMouseUp, clickState: 2)
        case .rightClick:
            click(button: .right, downType: .rightMouseDown, upType: .rightMouseUp, clickState: 1)
        case .scroll(let dx, let dy):
            postScroll(dx: dx, dy: dy)
        case .missionControl:
            press(key: 126, modifiers: .maskControl)
        case .appExpose:
            press(key: 125, modifiers: .maskControl)
        case .previousSpace:
            press(key: 123, modifiers: .maskControl)
        case .nextSpace:
            press(key: 124, modifiers: .maskControl)
        case .zoomIn:
            press(key: 24, modifiers: [.maskAlternate, .maskCommand])
        case .zoomOut:
            press(key: 27, modifiers: [.maskAlternate, .maskCommand])
        }
    }

    private func movePointer(dx: Double, dy: Double) {
        guard let current = CGEvent(source: nil)?.location else { return }
        let destination = CGPoint(x: current.x + dx, y: current.y + dy)
        CGEvent(
            mouseEventSource: nil,
            mouseType: .mouseMoved,
            mouseCursorPosition: destination,
            mouseButton: .left
        )?.post(tap: .cghidEventTap)
    }

    private func postScroll(dx: Double, dy: Double) {
        let horizontal = Int32(min(120, max(-120, dx.rounded())))
        let vertical = Int32(min(120, max(-120, dy.rounded())))
        guard horizontal != 0 || vertical != 0,
              let event = CGEvent(
                scrollWheelEvent2Source: nil,
                units: .pixel,
                wheelCount: 2,
                wheel1: vertical,
                wheel2: horizontal,
                wheel3: 0
              ) else {
            return
        }
        event.post(tap: .cghidEventTap)
    }

    private func click(
        button: CGMouseButton,
        downType: CGEventType,
        upType: CGEventType,
        clickState: Int64
    ) {
        guard let location = CGEvent(source: nil)?.location else { return }
        let down = CGEvent(
            mouseEventSource: nil,
            mouseType: downType,
            mouseCursorPosition: location,
            mouseButton: button
        )
        let up = CGEvent(
            mouseEventSource: nil,
            mouseType: upType,
            mouseCursorPosition: location,
            mouseButton: button
        )
        down?.setIntegerValueField(.mouseEventClickState, value: clickState)
        up?.setIntegerValueField(.mouseEventClickState, value: clickState)
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    private func press(key: CGKeyCode, modifiers: CGEventFlags) {
        let down = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true)
        let up = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: false)
        down?.flags = modifiers
        up?.flags = modifiers
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}
