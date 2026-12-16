import AppKit
import AVFoundation

/// Centralizes transitions that affect both capture sources.
@MainActor
final class ScanLifecycle: NSObject {
    private let scanner: ScanCoordinator
    private let camera: CameraModel
    private let permissions: PermissionService
    private let workspace: NotificationCenter
    private let application: NotificationCenter
    var accessNeeded: () -> Void = {}
    var onSuspend: () -> Void = {}

    init(scanner: ScanCoordinator, camera: CameraModel, permissions: PermissionService,
         workspace: NotificationCenter = NSWorkspace.shared.notificationCenter,
         application: NotificationCenter = .default) {
        self.scanner = scanner
        self.camera = camera
        self.permissions = permissions
        self.workspace = workspace
        self.application = application
        super.init()
        camera.canStart = { [weak scanner] in scanner?.canStart == true }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(self, selector: #selector(suspend), name: name, object: nil)
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        workspace.addObserver(self, selector: #selector(layoutChanged),
                              name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        application.addObserver(self, selector: #selector(layoutChanged),
                                name: NSApplication.didChangeScreenParametersNotification, object: nil)
        application.addObserver(self, selector: #selector(refresh),
                                name: NSApplication.didBecomeActiveNotification, object: nil)
    }

    @objc func suspend() {
        scanner.cancel()
        camera.pause()
        onSuspend()
    }

    @objc func layoutChanged() {
        if scanner.scanning || scanner.pendingBatch != nil { scanner.cancel() }
    }

    @objc func refresh() {
        permissions.refresh()
        if !permissions.screenGranted { layoutChanged() }
        if camera.phase == .live && permissions.cameraAuthorization != .authorized {
            camera.accessRevoked()
        }
    }

    func scanScreen() {
        guard scanner.canStart, camera.phase != .selecting else { return }
        refresh()
        guard permissions.screenGranted else {
            accessNeeded()
            permissions.requestScreen(explicit: false)
            return
        }
        camera.pause()
        permissions.didStartScreen()
        scanner.start()
    }
}
