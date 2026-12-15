import XCTest
@testable import QRSCAN

final class ResultRouterTests: XCTestCase {
    private func code(_ payload: String) -> DetectedQRCode {
        DetectedQRCode(payload: payload, bounds: .zero)
    }

    func testOnlyValidWebURLsOpen() {
        let router = ResultRouter()
        for value in ["https://example.com", "HTTP://example.com/a?b=c#d", "http://localhost:8080", "https://[::1]/", "https://example.com/a%20b"] {
            guard case .web = router.route([code(value)]) else {
                XCTFail("Expected valid web URL: \(value)"); continue
            }
        }
    }

    func testNonWebAndMalformedPayloadsPreserveOriginalText() {
        let router = ResultRouter()
        let values = ["", "hello 世界", "WIFI:T:WPA;S:test;P:password;;", "javascript:alert(1)",
            "file:///tmp/test", "mailto:test@example.com", "tel:1234", "custom://host", "https://",
            "https:example.com", "https://example.com:99999", "https://example.com:0", "https://example.com/%zz",
            "https://exa mple.com", " https://example.com", "https://example.com\n", "https://example.com/\u{0}",
            "https://user:password@example.com", "www.example.com", "//example.com"]
        for value in values { XCTAssertEqual(router.route([code(value)]), .text(value), value) }
    }

    func testZeroAndMultipleOccurrencesDoNotOpen() {
        let router = ResultRouter()
        XCTAssertEqual(router.route([]), .none)
        XCTAssertEqual(router.route([code("https://example.com"), code("https://example.com")]), .multiple(2))
    }
}
