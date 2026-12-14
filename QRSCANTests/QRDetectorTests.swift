import XCTest
import CoreImage
@testable import QRSCAN

final class QRDetectorTests: XCTestCase {
    private func fixture(_ text: String) throws -> CGImage {
        let filter = try XCTUnwrap(CIFilter(name: "CIQRCodeGenerator"))
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        let output = try XCTUnwrap(filter.outputImage).transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let background = CIImage(color: .white).cropped(to: output.extent.insetBy(dx: -40, dy: -40))
        return try XCTUnwrap(CIContext().createCGImage(output.composited(over: background), from: background.extent))
    }

    func testURLAndUnicodeTextRoundTrip() throws {
        for payload in ["https://example.com/qrscan", "Hello QRSCAN 世界"] {
            let results = try QRDetector().detect(in: fixture(payload))
            XCTAssertEqual(results.map(\.payload), [payload])
            let bounds = try XCTUnwrap(results.first?.bounds)
            XCTAssertGreaterThan(bounds.width, 0)
            XCTAssertTrue(CGRect(x: 0, y: 0, width: 1, height: 1).contains(bounds))
        }
    }

    func testBlankImageHasNoCodes() throws {
        let blank = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 400, height: 400))
        let image = try XCTUnwrap(CIContext().createCGImage(blank, from: blank.extent))
        XCTAssertTrue(try QRDetector().detect(in: image).isEmpty)
    }

    func testSeparateOccurrencesWithSamePayloadAreRetained() throws {
        let qr = CIImage(cgImage: try fixture("https://example.com"))
        let shifted = qr.transformed(by: CGAffineTransform(translationX: qr.extent.width + 80, y: 0))
        let extent = qr.extent.union(shifted.extent)
        let combined = qr.composited(over: shifted).composited(over: CIImage(color: .white).cropped(to: extent))
        let image = try XCTUnwrap(CIContext().createCGImage(combined, from: extent))
        let results = try QRDetector().detect(in: image)
        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(Set(results.map(\.payload)), ["https://example.com"])
    }
}
