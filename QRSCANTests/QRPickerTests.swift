import XCTest
import AppKit
import CoreImage
@testable import QRSCAN

@MainActor
final class QRPickerTests: XCTestCase {
    private func frame(_ screen: NSScreen, codes: [DetectedQRCode]) throws -> CapturedFrame {
        let id = try XCTUnwrap(screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)
        let image = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 400, height: 300))
        return CapturedFrame(id: UUID(), displayID: id.uint32Value, displayBounds: screen.frame,
            image: try XCTUnwrap(CIContext().createCGImage(image, from: image.extent)), codes: codes)
    }

    private func batch(_ screen: NSScreen) throws -> ScanBatch {
        try ScanBatch(frames: [frame(screen, codes: [
            DetectedQRCode(payload: "hello 世界", bounds: CGRect(x: 0.6, y: 0.5, width: 0.2, height: 0.2)),
            DetectedQRCode(payload: "https://example.com/hidden", bounds: CGRect(x: 0.1, y: 0.5, width: 0.2, height: 0.2))
        ])])
    }

    func testSameSitePreviewsUsePathsWithoutQueryOrFragment() async throws {
        let screen = try XCTUnwrap(NSScreen.screens.first)
        let codes = ["https://example.com/first?token=abc", "https://example.com/second#hidden"]
            .map { DetectedQRCode(payload: $0, bounds: .zero) }
        let value = try ScanBatch(frames: [frame(screen, codes: codes)])
        XCTAssertEqual(Set(QRChoice.ordered(in: value).map(\.preview)), ["example.com/first", "example.com/second"])
    }

    func testPortraitAndNegativeOriginGeometry() async throws {
        let choice = QRChoice(frameID: UUID(), index: 0,
            bounds: CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25), preview: "")
        XCTAssertEqual(choice.rect(in: CGRect(x: -1080, y: -200, width: 1080, height: 1920)),
                       CGRect(x: -810, y: 760, width: 540, height: 480))
        let local = choice.rect(in: CGRect(x: 0, y: 0, width: 1440, height: 900))
        XCTAssertEqual(local, CGRect(x: 360, y: 450, width: 720, height: 225))
        XCTAssertEqual(choice.rect(in: CGRect(x: 0, y: 0, width: 2880, height: 1800)),
                       local.applying(CGAffineTransform(scaleX: 2, y: 2)))
    }

    func testKeyboardFocusWrapAndReturnReleaseWindowBeforeAction() async throws {
        let screen = try XCTUnwrap(NSScreen.screens.first)
        let value = try batch(screen)
        var picked: [QRChoice] = []
        weak var active: QRPicker?
        let picker = QRPicker(batch: value, choose: { choice in
            XCTAssertTrue(active?.windows.isEmpty == true)
            picked.append(choice)
        }, cancel: { XCTFail("Unexpected cancel") })
        active = picker
        XCTAssertTrue(picker.prepare(screens: [screen]))
        defer { picker.close() }
        let window = try XCTUnwrap(picker.windows.first)
        XCTAssertEqual(window.frame, screen.frame)
        let buttons = try XCTUnwrap(window.contentView).subviews.compactMap { $0 as? CodeButton }
        XCTAssertEqual(buttons.count, 2)
        XCTAssertTrue(buttons[0].selectedCode)
        XCTAssertTrue(buttons[0].accessibilityLabel()?.contains("example.com") == true)
        XCTAssertEqual(buttons[0].frame.minX, screen.frame.width * 0.1, accuracy: 0.01)
        func press(_ code: UInt16, _ flags: NSEvent.ModifierFlags = []) throws {
            let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: "",
                charactersIgnoringModifiers: "", isARepeat: false, keyCode: code))
            window.sendEvent(event)
        }
        try press(48, .shift)
        XCTAssertTrue(buttons[1].selectedCode)
        try press(48)
        XCTAssertTrue(buttons[0].selectedCode)
        try press(36)
        XCTAssertEqual(picked.map(\.index), [1])
        XCTAssertNil(window.contentView)
        XCTAssertFalse(picker.handleKey(36, backwards: false))
    }

    func testHoverAndButtonActionSelectOnlyOneOccurrence() async throws {
        let screen = try XCTUnwrap(NSScreen.screens.first)
        var picked: [QRChoice] = []
        let picker = QRPicker(batch: try batch(screen), choose: { picked.append($0) }, cancel: {})
        XCTAssertTrue(picker.prepare(screens: [screen]))
        defer { picker.close() }
        let canvas = try XCTUnwrap(picker.windows.first?.contentView)
        let button = try XCTUnwrap(canvas.subviews.compactMap { $0 as? CodeButton }.last)
        XCTAssertTrue(canvas.hitTest(CGPoint(x: button.frame.midX, y: button.frame.midY)) === button)
        button.onHover?()
        XCTAssertTrue(button.selectedCode)
        button.performClick(nil)
        button.performClick(nil)
        XCTAssertEqual(picked.map(\.preview), ["hello 世界"])
        XCTAssertTrue(picker.windows.isEmpty)
    }

    func testEscapeAndScreenMismatchNeverSelect() async throws {
        let screen = try XCTUnwrap(NSScreen.screens.first)
        var cancelled = 0
        let picker = QRPicker(batch: try batch(screen), choose: { _ in XCTFail("Unexpected route") },
                              cancel: { cancelled += 1 })
        XCTAssertFalse(picker.prepare(screens: []))
        XCTAssertTrue(picker.prepare(screens: [screen]))
        XCTAssertTrue(picker.handleKey(53, backwards: false))
        XCTAssertEqual(cancelled, 1)
        XCTAssertTrue(picker.windows.isEmpty)
    }
}
