import XCTest
@testable import QRSCAN

final class ShortcutTests: XCTestCase {
    func testInvalidStoredKeyAndUnmodifiedKeysAreRejected() {
        var shortcut = Shortcut()
        shortcut.key = "invalid"
        XCTAssertFalse(shortcut.isValid)
        shortcut.key = "Q"
        shortcut.control = false
        XCTAssertFalse(shortcut.isValid)
        shortcut.command = true
        XCTAssertTrue(shortcut.isValid)
    }

    func testConflictKeepsPreviousRegistration() throws {
        let original = Shortcut(key: "J", control: true, option: true, shift: true, command: true)
        let occupied = Shortcut(key: "K", control: true, option: true, shift: true, command: true)
        let first = ShortcutService()
        let second = ShortcutService()
        let probe = ShortcutService()
        try first.register(original)
        try second.register(occupied)
        XCTAssertThrowsError(try first.register(occupied))
        XCTAssertThrowsError(try probe.register(original), "A failed replacement must keep the original registration")
        withExtendedLifetime((first, second, probe)) {}
    }

    func testReplacementReleasesOldRegistration() throws {
        let original = Shortcut(key: "J", control: true, option: true, shift: true, command: true)
        let replacement = Shortcut(key: "K", control: true, option: true, shift: true, command: true)
        let first = ShortcutService()
        let probe = ShortcutService()
        try first.register(original)
        try first.register(replacement)
        XCTAssertNoThrow(try probe.register(original))
        withExtendedLifetime((first, probe)) {}
    }

    func testPersistenceRoundTrip() throws {
        let shortcut = Shortcut(key: "A", control: false, option: true, shift: false, command: true)
        XCTAssertEqual(try JSONDecoder().decode(Shortcut.self, from: JSONEncoder().encode(shortcut)), shortcut)
    }
}
