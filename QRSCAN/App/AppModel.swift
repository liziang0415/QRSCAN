import AppKit
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var shortcut: Shortcut
    @Published var shortcutStatus = ""
    @Published var shortcutFailed = false
    @Published var scanStatus = "Ready for a screen scan diagnostic."
    @Published private(set) var scanning = false
    let permissions = PermissionService()
    let shortcuts = ShortcutService()
    private let capture = ScreenCaptureService()
    var showSettings: (() -> Void)?

    init() {
        if let data = UserDefaults.standard.data(forKey: "shortcut"),
           let saved = try? JSONDecoder().decode(Shortcut.self, from: data), saved.isValid {
            shortcut = saved
        } else { shortcut = Shortcut() }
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

    func scanScreen() {
        guard !scanning else { return }
        permissions.refresh()
        guard permissions.screenGranted else {
            scanStatus = "Allow screen recording, then try Scan Screen again. If macOS requests a relaunch, quit and reopen QRSCAN."
            showSettings?()
            permissions.requestScreen()
            return
        }
        scanning = true
        scanStatus = "Scanning connected displays…"
        Task {
            defer { scanning = false; showSettings?() }
            do {
                let report = try await capture.diagnose()
                scanStatus = "Scanned \(report.displays) display(s). Found \(report.codes) QR code(s). Browser opening and selection will arrive in the next milestones."
            } catch {
                scanStatus = "Scan failed: \(error.localizedDescription)"
            }
        }
    }
}
