import AppKit
import AVFoundation
import XCTest
@testable import QRSCAN

@MainActor
final class SettingsTests: XCTestCase {
    private let original = Shortcut(key: "J", control: true, option: true, shift: true, command: true)

    private func preferences() throws -> UserDefaults {
        let suite = "QRSCANTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        defaults.set(try JSONEncoder().encode(original), forKey: "shortcut")
        return defaults
    }

    private func model(_ defaults: UserDefaults, permission: PermissionService? = nil) -> AppModel {
        AppModel(defaults: defaults, permissions: permission ?? PermissionService(checkScreen: { false },
            askScreen: { XCTFail("Unexpected access request") }, checkCamera: { .notDetermined }),
            login: LoginItem(read: { .notRegistered }, change: { _ in XCTFail("Unexpected login change") }))
    }

    private func press(_ code: UInt16, _ flags: NSEvent.ModifierFlags = [], repeated: Bool = false) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
            timestamp: 0, windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "",
            isARepeat: repeated, keyCode: code))
    }

    func testWelcomeOnceAndSkipOnUpgrade() async throws {
        let defaults = try preferences()
        let app = model(defaults)
        XCTAssertTrue(app.takeFirstLaunch())
        XCTAssertFalse(app.takeFirstLaunch())
        XCTAssertTrue(defaults.bool(forKey: "hasLaunched"))
    }

    func testKeyboardRecordingCancelAndFocusLoss() async throws {
        let app = model(try preferences())
        let window = SettingsWindow()
        window.model = app
        app.beginRecording()
        window.sendEvent(try press(12, .shift))
        XCTAssertNotNil(app.recordingHint)
        window.sendEvent(try press(12, .command, repeated: true))
        XCTAssertTrue(app.recording)
        window.sendEvent(try press(53))
        XCTAssertFalse(app.recording)
        app.beginRecording()
        XCTAssertFalse(app.record(try press(48)))
        XCTAssertFalse(app.recording)
        app.beginRecording()
        app.page = .permissions
        XCTAssertFalse(app.recording)
        app.page = .general
        app.beginRecording()
        app.shortcuts.keyChanged(pressed: true)
        XCTAssertFalse(app.recording)
        XCTAssertFalse(app.scanner.scanning)
        XCTAssertEqual(app.shortcut, original)
        XCTAssertNil(Shortcut.recorded(keyCode: 49, flags: .command))
        XCTAssertNil(Shortcut.recorded(keyCode: 12, flags: [.function, .control]))
    }

    func testConflictThenRecordAndRelaunch() async throws {
        let defaults = try preferences()
        let replacement = Shortcut(key: "K", control: true, option: true, shift: true, command: true)
        let event = try press(40, [.control, .option, .shift, .command])
        do {
            defaults.set(true, forKey: "hasLaunched")
            let app = model(defaults)
            XCTAssertFalse(app.takeFirstLaunch())
            XCTAssertNil(app.shortcutError)
            do {
                let other = ShortcutService()
                try other.register(replacement)
                app.beginRecording()
                XCTAssertTrue(app.record(event))
                XCTAssertNotNil(app.shortcutError)
                XCTAssertEqual(app.shortcut, original)
                XCTAssertEqual(try JSONDecoder().decode(Shortcut.self,
                    from: XCTUnwrap(defaults.data(forKey: "shortcut"))), original)
                withExtendedLifetime(other) {}
            }
            app.beginRecording()
            XCTAssertTrue(app.record(event))
            XCTAssertNil(app.shortcutError)
            XCTAssertEqual(app.shortcut, replacement)
            XCTAssertFalse(app.recording)
        }
        let relaunched = model(defaults)
        XCTAssertEqual(relaunched.shortcut, replacement)
        XCTAssertNil(relaunched.shortcutError)
    }

    func testPermissionRecoveryWaitsForExplicitAction() async throws {
        var screen = false
        var camera: AVAuthorizationStatus = .notDetermined
        var requests = 0
        let permissions = PermissionService(checkScreen: { screen }, askScreen: { requests += 1 },
                                            checkCamera: { camera })
        let app = model(try preferences(), permission: permissions)
        app.lifecycle.accessNeeded = { [weak app] in app?.page = .permissions }
        XCTAssertEqual(requests, 0)
        app.scanScreen()
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(app.page, .permissions)
        XCTAssertTrue(permissions.requestedScreen)
        XCTAssertEqual(permissions.cameraAuthorization, .notDetermined)
        camera = .denied
        app.lifecycle.refresh()
        screen = true
        camera = .authorized
        app.lifecycle.refresh()
        XCTAssertTrue(permissions.retryScreen)
        XCTAssertTrue(permissions.retryCamera)
        XCTAssertFalse(permissions.requestedScreen)
        XCTAssertFalse(app.scanner.scanning)
        XCTAssertEqual(app.camera.phase, .idle)
        permissions.didStartScreen()
        permissions.didStartCamera()
        XCTAssertFalse(permissions.retryScreen)
        XCTAssertFalse(permissions.retryCamera)
    }
}
