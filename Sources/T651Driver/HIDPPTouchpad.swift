import Foundation

struct HIDPPTouchpadInfo {
    let xSize: Int
    let ySize: Int
    let flipsY: Bool
}

enum HIDPPTouchpad {
    static func decode(reportID: UInt32, report: [UInt8], info: HIDPPTouchpadInfo) -> [TouchContact]? {
        let bytes: [UInt8]
        if report.first == UInt8(reportID) {
            bytes = report
        } else {
            bytes = [UInt8(reportID)] + report
        }

        switch reportID {
        case 0x02:
            return decodeMouseReport(bytes, info: info)
        case 0x11:
            return decodeHIDPPReport(bytes, info: info)
        default:
            return nil
        }
    }

    private static func decodeMouseReport(_ bytes: [UInt8], info: HIDPPTouchpadInfo) -> [TouchContact]? {
        guard bytes.count >= 21 else { return nil }
        let payload = Array(bytes[7...])
        let first = decodeMouseFinger(payload, idOffset: 2, info: info)
        let second = decodeMouseFinger(payload, idOffset: 8, info: info)
        return [first, second].compactMap { $0 }
    }

    private static func decodeHIDPPReport(_ bytes: [UInt8], info: HIDPPTouchpadInfo) -> [TouchContact]? {
        guard bytes.count >= 20 else { return nil }
        let first = decodeHIDPPFinger(bytes, offset: 6, info: info)
        let second = decodeHIDPPFinger(bytes, offset: 13, info: info)
        return [first, second].compactMap { $0 }
    }

    private static func decodeMouseFinger(
        _ bytes: [UInt8],
        idOffset: Int,
        info: HIDPPTouchpadInfo
    ) -> TouchContact? {
        guard bytes.count >= idOffset + 6 else { return nil }
        let fingerID = Int(bytes[idOffset])
        let x = Int(bytes[idOffset + 1]) | (Int(bytes[idOffset + 2]) << 8)
        let y = Int(bytes[idOffset + 3]) | (Int(bytes[idOffset + 4]) << 8)
        guard fingerID != 0, bytes[idOffset + 5] != 0 else { return nil }
        return contact(id: fingerID, x: x, y: y, info: info)
    }

    private static func decodeHIDPPFinger(
        _ bytes: [UInt8],
        offset: Int,
        info: HIDPPTouchpadInfo
    ) -> TouchContact? {
        guard bytes.count >= offset + 7 else { return nil }
        let contactType = bytes[offset] >> 6
        let x = (Int(bytes[offset] & 0x3f) << 8) | Int(bytes[offset + 1])
        let contactStatus = bytes[offset + 2] >> 6
        let y = (Int(bytes[offset + 2] & 0x3f) << 8) | Int(bytes[offset + 3])
        let fingerID = Int(bytes[offset + 6] >> 4)
        guard fingerID != 0, contactType == 0, contactStatus != 0 else { return nil }
        return contact(id: fingerID, x: x, y: y, info: info)
    }

    private static func contact(id: Int, x: Int, y: Int, info: HIDPPTouchpadInfo) -> TouchContact {
        let normalizedX = min(1, max(0, Double(x) / Double(max(info.xSize, 1))))
        let rawY = Double(y) / Double(max(info.ySize, 1))
        let normalizedY = min(1, max(0, info.flipsY ? 1 - rawY : rawY))
        return TouchContact(id: id, x: normalizedX, y: normalizedY)
    }
}
