import CoreFoundation
import Foundation
import IOKit.hid

final class HIDInput {
    private enum SetupState {
        case idle
        case waitingForFeature
        case waitingForInfo(featureIndex: UInt8)
        case waitingForEnable(featureIndex: UInt8, info: HIDPPTouchpadInfo)
        case ready(featureIndex: UInt8, info: HIDPPTouchpadInfo)
    }

    private var engine = GestureEngine()
    private let eventSink = EventSink()
    private var manager: IOHIDManager?
    private var device: IOHIDDevice?
    private var setupState = SetupState.idle
    private var lastLoggedContactCount: Int?

    func run() throws {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = manager

        let matching: [String: Any] = [
            kIOHIDVendorIDKey as String: 0x046d,
            kIOHIDProductIDKey as String: 0xb00c
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            guard let context else { return }
            Unmanaged<HIDInput>.fromOpaque(context).takeUnretainedValue().device = device
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDManagerRegisterInputReportCallback(manager, { context, result, _, _, reportID, report, reportLength in
            guard result == kIOReturnSuccess, let context else { return }
            let bytes = Array(UnsafeBufferPointer(start: report, count: Int(reportLength)))
            Unmanaged<HIDInput>.fromOpaque(context).takeUnretainedValue().receive(
                reportID: reportID,
                bytes: bytes
            )
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)

        let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        guard result == kIOReturnSuccess else {
            throw DriverError.couldNotOpenDevice(result)
        }

        print("Enabling Logitech HID++ raw touch reports; native pointer handling stays active.")
        print("Waiting for Logitech T651 HID input (vendor 0x046d, product 0xb00c)…")
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(500)) { [weak self] in
            self?.beginTouchpadSetup()
        }
        CFRunLoopRun()
    }

    private func beginTouchpadSetup() {
        guard device != nil else {
            print("T651 HID device was not available for HID++ setup.")
            return
        }
        setupState = .waitingForFeature
        guard sendCommand(featureIndex: 0, function: 0x01, parameters: [0x61, 0x00]) else {
            setupState = .idle
            return
        }
    }

    @discardableResult
    private func sendCommand(featureIndex: UInt8, function: UInt8, parameters: [UInt8]) -> Bool {
        guard let device else {
            print("Cannot send HID++ command because the T651 is not open.")
            return false
        }
        var report = [UInt8](repeating: 0, count: 20)
        report[0] = 0x11
        report[1] = 0xff
        report[2] = featureIndex
        report[3] = function
        for (index, parameter) in parameters.prefix(16).enumerated() {
            report[index + 4] = parameter
        }

        let result = report.withUnsafeBufferPointer { buffer in
            IOHIDDeviceSetReport(
                device,
                kIOHIDReportTypeOutput,
                CFIndex(0x11),
                buffer.baseAddress!,
                CFIndex(buffer.count)
            )
        }
        if result != kIOReturnSuccess {
            print("HID++ command failed (IOKit error \(result)).")
            return false
        }
        return true
    }

    private func receive(reportID: UInt32, bytes: [UInt8]) {
        guard reportID == 0x11 || reportID == 0x02 else { return }
        let fullReport = bytes.first == UInt8(reportID) ? bytes : [UInt8(reportID)] + bytes

        if reportID == 0x11 {
            receiveHIDPPResponse(fullReport)
        }

        guard case .ready(let featureIndex, let info) = setupState else { return }
        if reportID == 0x11,
           fullReport.count >= 20,
           (fullReport[2] != featureIndex || fullReport[3] != 0x00) {
            return
        }

        guard let contacts = HIDPPTouchpad.decode(reportID: reportID, report: fullReport, info: info) else {
            return
        }
        if lastLoggedContactCount != contacts.count {
            lastLoggedContactCount = contacts.count
            print("Active touch contacts: \(contacts.count)")
        }
        for action in engine.process(contacts, at: ProcessInfo.processInfo.systemUptime) {
            print("Recognized gesture: \(action)")
            eventSink.perform(action)
        }
    }

    private func receiveHIDPPResponse(_ report: [UInt8]) {
        guard report.count >= 20, report[0] == 0x11 else { return }
        switch setupState {
        case .waitingForFeature where report[2] == 0 && report[3] == 0x01:
            let featureIndex = report[4]
            guard featureIndex != 0 else {
                print("The T651 did not expose Logitech HID++ TouchpadRawXY (0x6100).")
                setupState = .idle
                return
            }
            setupState = .waitingForInfo(featureIndex: featureIndex)
            if !sendCommand(featureIndex: featureIndex, function: 0x01, parameters: []) {
                setupState = .idle
            }
        case .waitingForInfo(let featureIndex)
            where report[2] == featureIndex && report[3] == 0x01:
            let xSize = Int(report[4]) << 8 | Int(report[5])
            let ySize = Int(report[6]) << 8 | Int(report[7])
            guard xSize > 0, ySize > 0 else {
                print("The T651 returned invalid touchpad dimensions.")
                setupState = .idle
                return
            }
            let info = HIDPPTouchpadInfo(xSize: xSize, ySize: ySize, flipsY: report[12] == 0x01)
            setupState = .waitingForEnable(featureIndex: featureIndex, info: info)
            if !sendCommand(featureIndex: featureIndex, function: 0x21, parameters: [0x05]) {
                setupState = .idle
            }
        case .waitingForEnable(let featureIndex, let info)
            where report[2] == featureIndex && report[3] == 0x21:
            setupState = .ready(featureIndex: featureIndex, info: info)
            print("T651 raw multitouch enabled (\(info.xSize) × \(info.ySize)); place two fingers to test pinch.")
        case .waitingForEnable:
            break
        case .idle, .waitingForFeature, .waitingForInfo, .ready:
            break
        }
    }

    deinit {
        if let manager {
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        }
    }
}

private enum DriverError: Error, CustomStringConvertible {
    case couldNotOpenDevice(IOReturn)

    var description: String {
        switch self {
        case .couldNotOpenDevice(let result):
            "Could not open the HID manager (IOKit error \(result)). Check Device Control and Data Access " +
            "or Input Monitoring on older macOS."
        }
    }
}
