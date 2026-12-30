import ApplicationServices
import Foundation

if !AXIsProcessTrusted() {
    fputs(
        "A macOS permission is required to post scroll and shortcut events. " +
        "Grant T651Driver.app access under System Settings > Privacy & Security > Device Control and Data Access, " +
        "or enable Input Monitoring and Accessibility separately on older macOS, then restart the driver.\n",
        stderr
    )
}

do {
    try HIDInput().run()
} catch {
    fputs("t651-driver: \(error)\n", stderr)
    exit(EXIT_FAILURE)
}
