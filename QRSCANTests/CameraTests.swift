import XCTest
import CoreImage
import AppKit
@testable import QRSCAN

private final class FakeCamera: CameraSource, @unchecked Sendable {
    private let lock = NSLock()
    private var sink: AsyncStream<CameraEvent>.Continuation?
    private var starts = 0
    var count: Int { lock.withLock { starts } }
    var running: Bool { lock.withLock { sink != nil } }
    func frames() -> AsyncStream<CameraEvent> {
        AsyncStream { value in lock.withLock { sink = value; starts += 1 } }
    }
    func stop() { lock.withLock { sink?.finish(); sink = nil } }
    func send(_ event: CameraEvent) { lock.withLock { _ = sink?.yield(event) } }
}

@MainActor
final class CameraTests: XCTestCase {
    private func waitFor(_ condition: () -> Bool) async throws {
        for _ in 0..<300 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        throw WaitError.expired
    }
    private enum WaitError: Error { case expired }

    private func fixture(_ values: [String]) throws -> CapturedFrame {
        let area = CGRect(x: 0, y: 0, width: 900, height: 480)
        var image = CIImage(color: .white).cropped(to: area)
        for (index, value) in values.enumerated() {
            let filter = try XCTUnwrap(CIFilter(name: "CIQRCodeGenerator"))
            filter.setValue(Data(value.utf8), forKey: "inputMessage")
            let code = try XCTUnwrap(filter.outputImage).transformed(by: CGAffineTransform(scaleX: 10, y: 10))
            image = code.transformed(by: CGAffineTransform(translationX: CGFloat(index * 450 + 60), y: 90))
                .composited(over: image)
        }
        return try CameraCapture.analyze(XCTUnwrap(CIContext().createCGImage(image, from: area)))
    }

    func testStationaryLinkStopsAndOpensOncePerExplicitStart() async throws {
        let source = FakeCamera()
        var opened = [URL]()
        let camera = CameraModel(source: source, authorize: { true }, openURL: { opened.append($0); return true })
        let link = try fixture(["https://example.com"])
        camera.start()
        camera.start()
        try await waitFor { source.running }
        let blank = try fixture([])
        source.send(.frame(blank))
        try await waitFor { camera.frame?.id == blank.id }
        XCTAssertEqual(camera.phase, .live)
        for _ in 0..<5 { source.send(.frame(link)) }
        try await waitFor { opened.count == 1 }
        XCTAssertFalse(source.running)
        XCTAssertEqual(camera.frame?.id, link.id)
        XCTAssertEqual(source.count, 1)
        camera.start()
        try await waitFor { source.running }
        source.send(.frame(link))
        try await waitFor { opened.count == 2 }
        camera.reset()
        XCTAssertNil(camera.frame)
        XCTAssertFalse(source.running)
    }

    func testFrozenSelectionAndKeyboardUseExactFrame() async throws {
        let source = FakeCamera()
        let camera = CameraModel(source: source, authorize: { true }, openURL: { _ in XCTFail("Unexpected URL"); return false })
        let frame = try fixture(["https://example.com", "hello"])
        camera.start()
        try await waitFor { source.running }
        source.send(.frame(frame))
        try await waitFor { camera.phase == .selecting }
        XCTAssertFalse(source.running)
        XCTAssertEqual(camera.frame?.id, frame.id)
        let old = camera.choices[0]
        let window = CameraWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.camera = camera
        for key: UInt16 in [48, 36] {
            window.sendEvent(try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: key)))
        }
        camera.choose(old)
        guard case .result(let result) = camera.phase else { return XCTFail("Expected selected text") }
        XCTAssertEqual(result.payload, "hello")
        camera.reset()
        XCTAssertTrue(camera.choices.isEmpty)
    }

    func testDeniedAndScreenConflictDoNotStartCamera() async throws {
        let source = FakeCamera()
        let camera = CameraModel(source: source, authorize: { false }, openURL: { _ in false })
        camera.start()
        try await waitFor { camera.phase == .denied }
        camera.canStart = { false }
        camera.start()
        guard case .failed = camera.phase else { return XCTFail("Screen scan must block camera") }
        XCTAssertEqual(source.count, 0)
    }

    func testInterruptionRetryAndScreenPauseRejectLateFrame() async throws {
        let source = FakeCamera()
        let camera = CameraModel(source: source, authorize: { true }, openURL: { _ in XCTFail("Late URL"); return false })
        camera.start()
        try await waitFor { source.running }
        source.send(.failure("Camera interrupted"))
        try await waitFor { camera.phase == .failed("Camera interrupted") }
        XCTAssertFalse(source.running)
        camera.start()
        try await waitFor { source.running }
        source.send(.frame(try fixture(["https://example.com"])))
        camera.pause()
        await Task.yield()
        XCTAssertEqual(camera.phase, .paused)
        XCTAssertFalse(source.running)
        XCTAssertNil(camera.frame)
    }

    func testCloseWhilePermissionIsPending() async throws {
        let source = FakeCamera()
        var reply: CheckedContinuation<Bool, Never>?
        let camera = CameraModel(source: source, authorize: {
            await withCheckedContinuation { reply = $0 }
        }, openURL: { _ in false })
        camera.start()
        try await waitFor { reply != nil }
        camera.reset()
        reply?.resume(returning: true)
        await Task.yield()
        XCTAssertEqual(camera.phase, .idle)
        XCTAssertEqual(source.count, 0)
    }

    func testLetterboxingAndTopLeftCoordinateConversion() async {
        let area = CameraGeometry.fit(image: CGSize(width: 640, height: 480), in: CGSize(width: 640, height: 360))
        XCTAssertEqual(area, CGRect(x: 80, y: 0, width: 480, height: 360))
        let item = QRChoice(frameID: UUID(), index: 0,
                            bounds: CGRect(x: 0.25, y: 0.75, width: 0.25, height: 0.25), preview: "")
        XCTAssertEqual(CameraGeometry.target(item, in: area), CGRect(x: 200, y: 0, width: 120, height: 90))
    }
}
