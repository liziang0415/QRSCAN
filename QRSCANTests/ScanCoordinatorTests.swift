import XCTest
import CoreImage
@testable import QRSCAN

private actor CaptureGate {
    private var continuations: [CheckedContinuation<ScanBatch, Error>] = []
    var calls: Int { continuations.count }

    func capture() async throws -> ScanBatch {
        try await withCheckedThrowingContinuation { continuations.append($0) }
    }

    func finish(_ index: Int, with batch: ScanBatch) { continuations[index].resume(returning: batch) }
    func fail(_ index: Int) { continuations[index].resume(throwing: TestError.failedDisplay) }
    enum TestError: Error { case failedDisplay }
}

@MainActor
final class ScanCoordinatorTests: XCTestCase {
    private func batch(_ payloads: [String]) throws -> ScanBatch {
        let image = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 10, height: 10))
        let cgImage = try XCTUnwrap(CIContext().createCGImage(image, from: image.extent))
        return ScanBatch(frames: [CapturedFrame(id: UUID(), displayID: 1,
            displayBounds: CGRect(x: 0, y: 0, width: 10, height: 10), image: cgImage,
            codes: payloads.map { DetectedQRCode(payload: $0, bounds: CGRect(x: 0, y: 0, width: 1, height: 1)) })])
    }

    private func waitUntil(_ condition: () async -> Bool, file: StaticString = #filePath, line: UInt = #line) async throws {
        for _ in 0..<300 {
            if await condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition did not become true", file: file, line: line)
    }

    func testRepeatedTriggerStartsOneCaptureAndOpensOnce() async throws {
        let gate = CaptureGate()
        var opened: [URL] = []
        let scanner = ScanCoordinator(capture: { try await gate.capture() }, openURL: { opened.append($0); return true })
        scanner.start()
        scanner.start()
        try await waitUntil { await gate.calls == 1 }
        await gate.finish(0, with: try batch(["https://example.com"]))
        try await waitUntil { !scanner.scanning }
        XCTAssertEqual(opened.map(\.absoluteString), ["https://example.com"])
        XCTAssertNil(scanner.presentation)
        XCTAssertNil(scanner.pendingBatch)
    }

    func testCancelledOldCaptureCannotOpenOrOverwriteNewResult() async throws {
        let gate = CaptureGate()
        var opens = 0
        let scanner = ScanCoordinator(capture: { try await gate.capture() }, openURL: { _ in opens += 1; return true })
        scanner.start()
        try await waitUntil { await gate.calls == 1 }
        scanner.cancel()
        scanner.start()
        try await waitUntil { await gate.calls == 2 }
        await gate.finish(1, with: try batch(["Keep this text"]))
        try await waitUntil { scanner.presentation?.kind == .text }
        await gate.finish(0, with: try batch(["https://example.com/stale"]))
        // Allow the cancelled callback to return, including on a busy CI runner.
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(opens, 0)
        XCTAssertEqual(scanner.presentation?.payload, "Keep this text")
        scanner.dismiss()
    }

    func testFailureNeverRoutesPartialResults() async throws {
        let gate = CaptureGate()
        var opens = 0
        let scanner = ScanCoordinator(capture: { try await gate.capture() }, openURL: { _ in opens += 1; return true })
        scanner.start()
        try await waitUntil { await gate.calls == 1 }
        await gate.fail(0)
        try await waitUntil { scanner.presentation?.kind == .failure }
        XCTAssertEqual(opens, 0)
        XCTAssertNil(scanner.pendingBatch)
        XCTAssertTrue(scanner.presentation?.message.contains("No links were opened") == true)
        scanner.dismiss()
    }

    func testMultipleDisplaysRetainResultsUntilDismissed() async throws {
        let first = try batch(["https://example.com"])
        let second = try batch(["https://example.com"])
        let combined = ScanBatch(frames: first.frames + second.frames)
        var opens = 0
        let scanner = ScanCoordinator(capture: { combined }, openURL: { _ in opens += 1; return true })
        scanner.start()
        try await waitUntil { scanner.presentation?.kind == .multiple }
        XCTAssertEqual(opens, 0)
        XCTAssertEqual(scanner.pendingBatch?.frames.count, 2)
        XCTAssertFalse(scanner.canStart)
        scanner.dismiss()
        XCTAssertNil(scanner.pendingBatch)
        XCTAssertTrue(scanner.canStart)
    }

    func testBrowserFailureKeepsOriginalLinkCopyable() async throws {
        let value = try batch(["https://example.com/path"])
        let scanner = ScanCoordinator(capture: { value }, openURL: { _ in false })
        scanner.start()
        try await waitUntil { scanner.presentation != nil }
        XCTAssertEqual(scanner.presentation?.kind, .failure)
        XCTAssertEqual(scanner.presentation?.payload, "https://example.com/path")
        scanner.dismiss()
    }

    func testTimeoutDiscardsLateResult() async throws {
        let gate = CaptureGate()
        var opens = 0
        let scanner = ScanCoordinator(timeoutNanoseconds: 100_000_000,
            capture: { try await gate.capture() }, openURL: { _ in opens += 1; return true })
        scanner.start()
        try await waitUntil { await gate.calls == 1 }
        try await waitUntil { scanner.presentation?.kind == .failure }
        await gate.finish(0, with: try batch(["https://example.com/late"]))
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(opens, 0)
        XCTAssertTrue(scanner.presentation?.message.contains("timed out") == true)
        scanner.dismiss()
    }

    func testNoCodeProducesNoticeAndAllowsAnotherScan() async throws {
        let value = try batch([])
        let scanner = ScanCoordinator(capture: { value }, openURL: { _ in XCTFail("Unexpected browser open"); return false })
        scanner.start()
        try await waitUntil { scanner.presentation != nil }
        XCTAssertEqual(scanner.presentation?.kind, .notice)
        XCTAssertTrue(scanner.canStart)
        scanner.dismiss()
    }
    func testOnlyCurrentChoiceCanRouteAndOnlyOnce() async throws {
        let value = try batch(["hello", "https://example.com/selected"])
        let stale = try batch(["old", "https://example.com/stale"])
        var opened: [URL] = []
        let scanner = ScanCoordinator(capture: { value }, openURL: { opened.append($0); return true })
        scanner.start()
        try await waitUntil { scanner.presentation?.kind == .multiple }
        scanner.choose(QRChoice.ordered(in: stale)[1])
        XCTAssertTrue(opened.isEmpty)
        let choice = try XCTUnwrap(QRChoice.ordered(in: value).first { $0.index == 1 })
        scanner.choose(choice)
        scanner.choose(choice)
        XCTAssertEqual(opened.map(\.absoluteString), ["https://example.com/selected"])
        XCTAssertNil(scanner.pendingBatch)
        XCTAssertNil(scanner.presentation)
        scanner.start()
        try await waitUntil { scanner.presentation?.kind == .multiple }
        scanner.choose(try XCTUnwrap(QRChoice.ordered(in: value).first { $0.index == 0 }))
        XCTAssertEqual(scanner.presentation?.payload, "hello")
        XCTAssertNil(scanner.pendingBatch)
        XCTAssertEqual(opened.count, 1)
    }

    func testDisplayChangeCancellationInvalidatesSelection() async throws {
        let value = try batch(["hello", "https://example.com/selected"])
        let scanner = ScanCoordinator(capture: { value }, openURL: { _ in XCTFail("Unexpected open"); return false })
        scanner.start()
        try await waitUntil { scanner.presentation?.kind == .multiple }
        scanner.cancel()
        scanner.choose(QRChoice.ordered(in: value)[1])
        XCTAssertNil(scanner.pendingBatch)
        XCTAssertNil(scanner.presentation)
        XCTAssertTrue(scanner.canStart)
    }
}
