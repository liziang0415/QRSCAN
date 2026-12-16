import CryptoKit
import XCTest
@testable import QRSCAN

private actor Requests {
    private(set) var count = 0
    func record() { count += 1 }
}

@MainActor
final class UpdateTests: XCTestCase {
    private let key = Curve25519.Signing.PrivateKey()
    private var feed: UpdateFeed {
        UpdateFeed(version: "0.3.0", build: 4, os: .init(majorVersion: 14, minorVersion: 1, patchVersion: 0),
                   publicKey: key.publicKey.rawRepresentation)
    }

    private func defaults() throws -> UserDefaults {
        let suite = "UpdateTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    private func release(_ version: String = "0.4.0", build: Int = 5, preview: Bool = false,
                         minimum: String = "14.0", draft: Bool = false) throws -> [String: Any] {
        let notice = UpdateNotice(version: version, build: build, minimumOS: minimum, preview: preview,
                                  notes: "Faster scanning", asset: "QRSCAN-\(version)-universal-unnotarized.dmg",
                                  digest: "sha256:" + String(repeating: "a", count: 64))
        let data = try JSONEncoder().encode(notice)
        let signature = try key.signature(for: data)
        return ["tag_name": "v" + version, "prerelease": preview, "draft": draft,
                "body": "Release notes\r\n<!-- QRSCAN-UPDATE-V1 \(data.base64EncodedString()).\(signature.base64EncodedString()) -->\r\n",
                "assets": [["state": "uploaded", "digest": notice.digest, "name": notice.asset]]]
    }

    private func encode(_ items: [[String: Any]]) throws -> Data {
        try JSONSerialization.data(withJSONObject: items)
    }

    private func waitForResult(_ checker: UpdateChecker) async throws {
        for _ in 0..<100 {
            if checker.lastSuccess != nil && checker.status != .checking { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("No completed check")
    }

    func testChannelBuildAndSystemVersionFiltering() async throws {
        let data = try encode([release("0.10.0", build: 7, preview: true), release(),
            release("0.5.0", build: 6, minimum: "14.1.1"), release("0.2.0", build: 100),
            release("0.6.0", build: 4), release("1.0.0", build: 8, draft: true)])
        XCTAssertEqual(try feed.latest(in: data, previews: false)?.version, "0.4.0")
        let preview = try XCTUnwrap(feed.latest(in: data, previews: true))
        XCTAssertEqual(preview.releaseURL.absoluteString, "https://github.com/liziang0415/QRSCAN/releases/tag/v0.10.0")
        XCTAssertNil(try feed.latest(in: encode([release("0.3.0"), release("0.1.1")]), previews: true))
    }

    func testInvalidSignaturesAndSubstitutionsFailClosed() async throws {
        var item = try release()
        let otherKey = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation
        let wrong = UpdateFeed(version: feed.version, build: feed.build, os: feed.os, publicKey: otherKey)
        let data = try encode([item])
        XCTAssertThrowsError(try wrong.latest(in: data, previews: true))
        XCTAssertThrowsError(try feed.latest(in: data.dropLast(), previews: true))
        for (field, value) in [("tag_name", "v0.5.0" as Any), ("prerelease", true), ("assets", []), ("body", "")] {
            item = try release()
            item[field] = value
            let modified = try encode([item])
            XCTAssertThrowsError(try feed.latest(in: modified, previews: true))
        }
        var modified = try release()
        modified["assets"] = [["state": "uploaded", "digest": "sha256:bad", "name": "QRSCAN-0.4.0-universal-unnotarized.dmg"]]
        XCTAssertThrowsError(try feed.latest(in: encode([modified]), previews: true))
    }

    func testOptInDailyCadenceAndRestart() async throws {
        let store = try defaults()
        let requests = Requests()
        let data = try encode([release()])
        let checker = UpdateChecker(defaults: store, feed: feed, previewBuild: false) {
            await requests.record()
            return data
        }
        XCTAssertFalse(checker.previews)
        checker.scheduleIfNeeded()
        checker.check(manually: false)
        await Task.yield()
        let before = await requests.count
        XCTAssertEqual(before, 0)
        checker.setAutomatic(true)
        try await waitForResult(checker)
        XCTAssertEqual(checker.notice?.build, 5)
        let next = UpdateChecker(defaults: store, feed: feed, previewBuild: false) {
            await requests.record()
            return data
        }
        XCTAssertEqual(next.lastSuccess, checker.lastSuccess)
        XCTAssertTrue(next.automatic)
        next.scheduleIfNeeded()
        try await Task.sleep(for: .milliseconds(50))
        let after = await requests.count
        XCTAssertEqual(after, 1)
        next.setAutomatic(false)
        checker.setAutomatic(false)
    }

    func testSkipIsOnlyForAutomaticChecksAndRemindClearsSkip() async throws {
        let data = try encode([release(preview: true)])
        let checker = UpdateChecker(defaults: try defaults(), feed: feed, previewBuild: true) { data }
        checker.check()
        try await waitForResult(checker)
        checker.dismiss(skip: true)
        checker.setAutomatic(true)
        checker.check(manually: false)
        try await waitForResult(checker)
        XCTAssertNil(checker.notice)
        checker.check()
        try await waitForResult(checker)
        XCTAssertEqual(checker.notice?.version, "0.4.0")
        checker.dismiss(skip: false)
        XCTAssertNil(checker.notice)
        checker.check(manually: false)
        try await waitForResult(checker)
        XCTAssertNotNil(checker.notice)
        checker.setPreviews(false)
        XCTAssertNil(checker.notice)
        checker.check()
        try await waitForResult(checker)
        XCTAssertEqual(checker.status, .current)
        checker.setAutomatic(false)
    }

    func testBackgroundFailureIsQuietAndManualFailureIsVisible() async throws {
        let checker = UpdateChecker(defaults: try defaults(), feed: feed) { throw URLError(.notConnectedToInternet) }
        checker.setAutomatic(true)
        checker.check(manually: false)
        for _ in 0..<100 where checker.status == .checking { await Task.yield() }
        XCTAssertEqual(checker.status, .idle)
        checker.check()
        for _ in 0..<100 where checker.status == .checking { await Task.yield() }
        XCTAssertEqual(checker.status, .unavailable)
        XCTAssertNil(checker.lastSuccess)
        checker.setAutomatic(false)
    }

    func testDisablingChecksRejectsLateResponses() async throws {
        let data = try encode([release()])
        let checker = UpdateChecker(defaults: try defaults(), feed: feed) {
            try? await Task.sleep(for: .milliseconds(50))
            return data
        }
        checker.setAutomatic(true)
        checker.check(manually: false)
        await Task.yield()
        checker.setAutomatic(false)
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertNil(checker.notice)
        XCTAssertNil(checker.lastSuccess)
        XCTAssertEqual(checker.status, .idle)
    }

    func testInvalidFeedDoesNotClaimSuccess() async throws {
        let checker = UpdateChecker(defaults: try defaults(), feed: feed) { Data("[]".utf8) }
        checker.check()
        for _ in 0..<100 where checker.status == .checking { await Task.yield() }
        XCTAssertEqual(checker.status, .invalid)
        XCTAssertNil(checker.lastSuccess)
        XCTAssertNil(checker.notice)
    }

    func testAutomaticOfferDoesNotChangeActiveCamera() async throws {
        let data = try encode([release()])
        let camera = CameraModel(source: IdleCamera(), authorize: { true }, openURL: { _ in
            XCTFail("No browser action expected")
            return false
        })
        defer { camera.reset() }
        camera.start()
        for _ in 0..<100 where camera.phase != .live { await Task.yield() }
        XCTAssertEqual(camera.phase, .live)
        let checker = UpdateChecker(defaults: try defaults(), feed: feed) { data }
        checker.setAutomatic(true)
        try await waitForResult(checker)
        XCTAssertNotNil(checker.notice)
        XCTAssertEqual(camera.phase, .live)
        checker.setAutomatic(false)
    }
}

private struct IdleCamera: CameraSource {
    func frames() -> AsyncStream<CameraEvent> { AsyncStream { _ in } }
    func stop() {}
}
