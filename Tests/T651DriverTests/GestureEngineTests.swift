import XCTest
@testable import T651Driver

final class GestureEngineTests: XCTestCase {
    func testOneFingerTapEmitsClick() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.5, 0.5)], at: 1)

        XCTAssertEqual(engine.process([], at: 1.1), [.click])
    }

    func testTwoQuickOneFingerTapsEmitDoubleClick() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.5, 0.5)], at: 1)
        XCTAssertEqual(engine.process([], at: 1.1), [.click])

        engine.process([contact(1, 0.5, 0.5)], at: 1.3)
        XCTAssertEqual(engine.process([], at: 1.4), [.doubleClick])
    }

    func testTwoFingerTapEmitsRightClick() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.45, 0.5), contact(2, 0.55, 0.5)], at: 1)

        XCTAssertEqual(engine.process([], at: 1.1), [.rightClick])
    }

    func testSecondFingerTapWithAnchorHeldEmitsRightClick() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.5, 0.5)], at: 1)
        engine.process([contact(1, 0.5, 0.5), contact(2, 0.55, 0.5)], at: 1.05)

        XCTAssertEqual(engine.process([contact(1, 0.5, 0.5)], at: 1.15), [.rightClick])
        XCTAssertTrue(engine.process([], at: 1.2).isEmpty)
    }

    func testOneFingerMovementEmitsPointerDelta() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.5, 0.5)], at: 1)

        let actions = engine.process([contact(1, 0.51, 0.49)], at: 1.1)
        guard let action = actions.first, case .pointer(let dx, let dy) = action else {
            return XCTFail("Expected one-finger pointer movement.")
        }
        XCTAssertEqual(dx, 16, accuracy: 0.001)
        XCTAssertEqual(dy, -16, accuracy: 0.001)
    }

    func testOneFingerDragDoesNotEmitClick() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.5, 0.5)], at: 1)
        engine.process([contact(1, 0.6, 0.5)], at: 1.1)

        XCTAssertFalse(engine.process([], at: 1.2).contains(.click))
    }

    func testTwoFingerTranslationEmitsScroll() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.4, 0.5), contact(2, 0.6, 0.5)], at: 1)

        let actions = engine.process([contact(1, 0.4, 0.48), contact(2, 0.6, 0.48)], at: 1.1)
        guard let action = actions.first, case .scroll(let dx, let dy) = action else {
            return XCTFail("Expected two-finger scrolling.")
        }
        XCTAssertEqual(dx, 0, accuracy: 0.001)
        XCTAssertEqual(dy, 80, accuracy: 0.001)
    }

    func testTwoFingerScrollDoesNotBecomeRightClickOnRelease() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.4, 0.5), contact(2, 0.6, 0.5)], at: 1)
        engine.process([contact(1, 0.4, 0.48), contact(2, 0.6, 0.48)], at: 1.1)

        XCTAssertFalse(engine.process([], at: 1.2).contains(.rightClick))
    }

    func testThreeFingerHorizontalSwipeChangesSpace() {
        var engine = GestureEngine()
        engine.process([
            contact(1, 0.4, 0.5), contact(2, 0.5, 0.5), contact(3, 0.6, 0.5)
        ], at: 1)
        engine.process([
            contact(1, 0.3, 0.5), contact(2, 0.4, 0.5), contact(3, 0.5, 0.5)
        ], at: 1.1)

        let actions = engine.process([contact(1, 0.3, 0.5), contact(2, 0.4, 0.5)], at: 1.2)
        XCTAssertEqual(actions, [.previousSpace])
        XCTAssertTrue(engine.process([], at: 1.3).isEmpty)
    }

    func testPinchOutEmitsZoomIn() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.45, 0.5), contact(2, 0.55, 0.5)], at: 1)

        let actions = engine.process([contact(1, 0.42, 0.5), contact(2, 0.58, 0.5)], at: 1.1)
        XCTAssertEqual(actions, [.zoomIn])
    }

    func testPinchDoesNotEmitScrollWhileZooming() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.45, 0.5), contact(2, 0.55, 0.5)], at: 1)

        let intent = engine.process([contact(1, 0.44, 0.5), contact(2, 0.56, 0.5)], at: 1.1)
        XCTAssertFalse(intent.contains(where: isScroll))

        let zoom = engine.process([contact(1, 0.42, 0.5), contact(2, 0.58, 0.5)], at: 1.2)
        XCTAssertEqual(zoom, [.zoomIn])

        let continuedPinch = engine.process([contact(1, 0.46, 0.51), contact(2, 0.64, 0.51)], at: 1.3)
        XCTAssertFalse(continuedPinch.contains(where: isScroll))
        XCTAssertFalse(engine.process([], at: 1.4).contains(.rightClick))
    }

    func testPinchReleaseDoesNotEmitTapClick() {
        var engine = GestureEngine()
        engine.process([contact(1, 0.45, 0.5), contact(2, 0.55, 0.5)], at: 1)
        engine.process([contact(1, 0.42, 0.5), contact(2, 0.58, 0.5)], at: 1.1)
        engine.process([contact(1, 0.5, 0.5)], at: 1.2)

        XCTAssertFalse(engine.process([], at: 1.3).contains(.click))
    }

    func testHIDPPRawContactsDrivePinchZoom() {
        let info = HIDPPTouchpadInfo(xSize: 100, ySize: 100, flipsY: false)
        var engine = GestureEngine()
        let start = HIDPPTouchpad.decode(
            reportID: 0x11,
            report: rawReport(firstX: 45, secondX: 55),
            info: info
        )!
        let expanded = HIDPPTouchpad.decode(
            reportID: 0x11,
            report: rawReport(firstX: 40, secondX: 60),
            info: info
        )!

        XCTAssertEqual(start.count, 2)
        XCTAssertTrue(engine.process(start, at: 1).isEmpty)
        XCTAssertEqual(engine.process(expanded, at: 1.1), [.zoomIn])
    }

    private func contact(_ id: Int, _ x: Double, _ y: Double) -> TouchContact {
        TouchContact(id: id, x: x, y: y)
    }

    private func isScroll(_ action: GestureAction) -> Bool {
        if case .scroll = action { return true }
        return false
    }

    private func rawReport(firstX: Int, secondX: Int) -> [UInt8] {
        var report = [UInt8](repeating: 0, count: 20)
        report[0] = 0x11
        report[1] = 0xff
        report[2] = 0x07
        report[3] = 0
        report[12] = 0x11
        report[19] = 0x22
        setFinger(in: &report, at: 6, id: 1, x: firstX, y: 50)
        setFinger(in: &report, at: 13, id: 2, x: secondX, y: 50)
        return report
    }

    private func setFinger(in report: inout [UInt8], at offset: Int, id: UInt8, x: Int, y: Int) {
        report[offset] = UInt8((x >> 8) & 0x3f)
        report[offset + 1] = UInt8(x & 0xff)
        report[offset + 2] = 0x40 | UInt8((y >> 8) & 0x3f)
        report[offset + 3] = UInt8(y & 0xff)
        report[offset + 6] = id << 4
    }
}
