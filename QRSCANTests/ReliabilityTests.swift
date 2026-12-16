import AppKit
import AVFoundation
import ServiceManagement
import XCTest
@testable import QRSCAN

private final class AccessState {
    var screen = false
    var camera: AVAuthorizationStatus = .authorized
    var prompts = 0
}

private struct WaitingCamera: CameraSource {
    func frames() -> AsyncStream<CameraEvent> { AsyncStream { _ in } }
    func stop() {}
}

@MainActor
final class ReliabilityTests: XCTestCase {
    private let workspace = NotificationCenter()
    private let application = NotificationCenter()

    private func system(_ access: AccessState) -> (ScanLifecycle, ScanCoordinator, CameraModel) {
        let permissions = PermissionService(checkScreen: { access.screen },
            askScreen: { access.prompts += 1 }, checkCamera: { access.camera })
        let scanner = ScanCoordinator(capture: {
            try await Task.sleep(nanoseconds: 5_000_000_000)
            return ScanBatch(frames: [])
        }, openURL: { _ in XCTFail("Unexpected screen action"); return false })
        let camera = CameraModel(source: WaitingCamera(), authorize: { access.camera == .authorized },
                                 openURL: { _ in XCTFail("Unexpected camera action"); return false })
        let lifecycle = ScanLifecycle(scanner: scanner, camera: camera, permissions: permissions,
                                      workspace: workspace, application: application)
        return (lifecycle, scanner, camera)
    }

    private func waitForLive(_ camera: CameraModel) async throws {
        for _ in 0..<100 {
            if camera.phase == .live { return }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTFail("Camera never became live")
    }

    func testScreenDenialRecoveryAndRevocation() async {
        let access = AccessState()
        let (lifecycle, scanner, _) = system(access)
        var help = false
        lifecycle.accessNeeded = { help = true }
        lifecycle.scanScreen()
        lifecycle.scanScreen()
        XCTAssertTrue(help)
        XCTAssertEqual(access.prompts, 1)
        XCTAssertFalse(scanner.scanning)
        access.screen = true
        lifecycle.scanScreen()
        XCTAssertTrue(scanner.scanning)
        access.screen = false
        application.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        XCTAssertFalse(scanner.scanning)
        lifecycle.scanScreen()
        XCTAssertEqual(access.prompts, 2)
    }

    func testCameraRevocationAndRetry() async throws {
        let access = AccessState()
        let (lifecycle, _, camera) = system(access)
        defer { withExtendedLifetime(lifecycle) {} }
        camera.start()
        try await waitForLive(camera)
        access.camera = .denied
        application.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        XCTAssertEqual(camera.phase, .denied)
        access.camera = .authorized
        camera.start()
        try await waitForLive(camera)
        camera.reset()
    }

    func testModeSwitchStopsCameraOnlyWhenScreenCanStart() async throws {
        let access = AccessState()
        let (lifecycle, scanner, camera) = system(access)
        camera.start()
        try await waitForLive(camera)
        lifecycle.scanScreen()
        XCTAssertEqual(camera.phase, .live)
        access.screen = true
        lifecycle.scanScreen()
        XCTAssertEqual(camera.phase, .paused)
        XCTAssertTrue(scanner.scanning)
        camera.start()
        guard case .failed = camera.phase else { return XCTFail("Concurrent camera start") }
        scanner.cancel()
    }

    func testSleepWakeAndSpacesDiscardActiveSessions() async throws {
        let access = AccessState()
        access.screen = true
        let (lifecycle, scanner, camera) = system(access)
        for event in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.willSleepNotification,
                      NSWorkspace.sessionDidResignActiveNotification] {
            lifecycle.scanScreen()
            XCTAssertTrue(scanner.scanning)
            workspace.post(name: event, object: nil)
            XCTAssertFalse(scanner.scanning)
        }
        lifecycle.scanScreen()
        application.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        XCTAssertFalse(scanner.scanning)
        camera.start()
        try await waitForLive(camera)
        workspace.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
        XCTAssertEqual(camera.phase, .paused)
        XCTAssertNil(camera.frame)
        XCTAssertNil(scanner.pendingBatch)
    }

    func testHeldKeyAndMissedReleaseDuringSleep() async {
        let shortcut = ShortcutService()
        var count = 0
        shortcut.onPress = { count += 1 }
        for _ in 0..<50 { shortcut.keyChanged(pressed: true) }
        XCTAssertEqual(count, 1)
        shortcut.keyChanged(pressed: false)
        shortcut.keyChanged(pressed: true)
        shortcut.resetKeyState()
        shortcut.keyChanged(pressed: true)
        XCTAssertEqual(count, 3)
    }

    func testFrameCadenceBoundsWorkAndResumesWithoutCatchUpBurst() async {
        var cadence = CameraCadence()
        let frames = (0..<300).compactMap { cadence.sample(at: Double($0) / 30) }
        XCTAssertEqual(frames.count, 150)
        XCTAssertEqual(frames.filter { $0 }.count, 75)
        XCTAssertEqual(cadence.sample(at: 60), true)
        XCTAssertNil(cadence.sample(at: 60.001))
    }

    func testLoginItemReflectsApprovalAndExternalChanges() async {
        var state = SMAppService.Status.notRegistered
        var writes = 0
        let login = LoginItem(read: { state }, change: { enabled in
            writes += 1
            state = enabled ? .requiresApproval : .notRegistered
        })
        XCTAssertFalse(login.requested)
        XCTAssertEqual(writes, 0)
        login.set(true)
        login.set(true)
        XCTAssertEqual(writes, 1)
        XCTAssertEqual(login.status, .requiresApproval)
        state = .enabled
        login.refresh()
        XCTAssertTrue(login.requested)
        login.set(false)
        XCTAssertFalse(login.requested)
        XCTAssertEqual(writes, 2)
    }

    func testLoginFailureDoesNotClaimSuccess() async {
        let login = LoginItem(read: { .notRegistered }, change: { _ in throw CocoaError(.fileNoSuchFile) })
        login.set(true)
        XCTAssertFalse(login.requested)
        XCTAssertNotNil(login.error)
    }
}
