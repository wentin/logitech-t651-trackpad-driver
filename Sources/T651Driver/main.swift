import ApplicationServices
import Foundation

if !AXIsProcessTrusted() {
    fputs(
        "Accessibility permission is required to post scroll and shortcut events. " +
        "Grant it to T651Driver.app in System Settings > Privacy & Security, then restart the driver.\n",
        stderr
    )
}

do {
    try HIDInput().run()
} catch {
    fputs("t651-driver: \(error)\n", stderr)
    exit(EXIT_FAILURE)
}
