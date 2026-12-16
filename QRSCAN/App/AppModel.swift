import AppKit
import SwiftUI

enum SettingsPage: String, CaseIterable {
    case general = "General", permissions = "Permissions", about = "About"
}

@MainActor
final class AppModel: ObservableObject {
    @Published var page: SettingsPage = .general {
        didSet { if page != .general { stopRecording() } }
    }
    @Published private(set) var shortcut: Shortcut
    @Published private(set) var shortcutError: String?
    @Published private(set) var recording = false
    @Published private(set) var recordingHint: String?
    private let defaults: UserDefaults
    let permissions: PermissionService
    let shortcuts = ShortcutService()
    let camera = CameraModel(openURL: { NSWorkspace.shared.open($0) })
    let scanner: ScanCoordinator
    let lifecycle: ScanLifecycle
    let login: LoginItem
    let updates: UpdateChecker

    init(defaults: UserDefaults = .standard, permissions: PermissionService? = nil, login: LoginItem? = nil) {
        self.defaults = defaults
        updates = UpdateChecker(defaults: defaults)
        self.permissions = permissions ?? PermissionService()
        self.login = login ?? LoginItem()
        let capture = ScreenCaptureService()
        scanner = ScanCoordinator(capture: { try await capture.scan() }, openURL: { NSWorkspace.shared.open($0) })
        if let data = defaults.data(forKey: "shortcut"),
           let saved = try? JSONDecoder().decode(Shortcut.self, from: data), saved.isValid {
            shortcut = saved
        } else { shortcut = Shortcut() }
        lifecycle = ScanLifecycle(scanner: scanner, camera: camera, permissions: self.permissions)
        lifecycle.onSuspend = { [weak self] in
            self?.shortcuts.resetKeyState()
            self?.stopRecording()
        }
        shortcuts.onPress = { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                // Carbon receives the already registered combination before the settings window.
                if self.recording { self.stopRecording() }
                else { self.scanScreen() }
            }
        }
        applyShortcut(shortcut)
    }

    func takeFirstLaunch() -> Bool {
        guard !defaults.bool(forKey: "hasLaunched") else { return false }
        defaults.set(true, forKey: "hasLaunched")
        return true
    }

    func beginRecording() {
        recordingHint = nil
        recording = true
    }

    func stopRecording() {
        recording = false
        recordingHint = nil
    }

    func record(_ event: NSEvent) -> Bool {
        guard recording, event.type == .keyDown else { return false }
        if event.isARepeat { return true }
        switch event.keyCode {
        case 53: stopRecording() // Escape
        case 48:
            stopRecording()
            return false // Let Tab move keyboard focus.
        default:
            guard let candidate = Shortcut.recorded(keyCode: event.keyCode, flags: event.modifierFlags) else {
                recordingHint = "Use Control or Command with a letter A–Z."
                return true
            }
            applyShortcut(candidate)
        }
        return true
    }

    func applyShortcut(_ candidate: Shortcut) {
        stopRecording()
        do {
            try shortcuts.register(candidate)
            shortcut = candidate
            defaults.set(try JSONEncoder().encode(candidate), forKey: "shortcut")
            shortcutError = nil
        } catch {
            shortcutError = error.localizedDescription
        }
    }

    func scanScreen() { lifecycle.scanScreen() }
}
