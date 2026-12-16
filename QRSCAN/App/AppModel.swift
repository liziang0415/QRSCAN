import AppKit
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var shortcut: Shortcut
    @Published var shortcutStatus = ""
    @Published var shortcutFailed = false
    let permissions = PermissionService()
    let shortcuts = ShortcutService()
    let camera = CameraModel(openURL: { NSWorkspace.shared.open($0) })
    let scanner: ScanCoordinator
    let lifecycle: ScanLifecycle
    let login = LoginItem()

    init() {
        let capture = ScreenCaptureService()
        scanner = ScanCoordinator(capture: { try await capture.scan() }, openURL: { NSWorkspace.shared.open($0) })
        if let data = UserDefaults.standard.data(forKey: "shortcut"),
           let saved = try? JSONDecoder().decode(Shortcut.self, from: data), saved.isValid {
            shortcut = saved
        } else { shortcut = Shortcut() }
        lifecycle = ScanLifecycle(scanner: scanner, camera: camera, permissions: permissions)
        lifecycle.onSuspend = { [weak shortcuts] in shortcuts?.resetKeyState() }
        shortcuts.onPress = { [weak self] in
            // Carbon's application event target runs on the main thread.
            MainActor.assumeIsolated { self?.scanScreen() }
        }
        applyShortcut(shortcut)
    }

    func applyShortcut(_ candidate: Shortcut) {
        do {
            try shortcuts.register(candidate)
            shortcut = candidate
            UserDefaults.standard.set(try JSONEncoder().encode(candidate), forKey: "shortcut")
            shortcutStatus = "Active: \(candidate.label)"
            shortcutFailed = false
        } catch {
            shortcutStatus = error.localizedDescription
            shortcutFailed = true
        }
    }

    func scanScreen() { lifecycle.scanScreen() }
}
