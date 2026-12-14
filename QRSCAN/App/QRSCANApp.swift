import AppKit
import SwiftUI

@main
struct QRSCANApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene { Settings { EmptyView() } }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var cameraWindow: NSWindow?
    private var model: AppModel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hosted unit tests must not register shortcuts or alter app preferences.
        guard NSClassFromString("XCTestCase") == nil else { return }
        model = AppModel()
        model.showSettings = { [weak self] in self?.openSettings() }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "qrcode.viewfinder", accessibilityDescription: "QRSCAN")
        let menu = NSMenu()
        menu.addItem(action("Scan Screen", #selector(scan)))
        menu.addItem(action("Camera Scan…", #selector(openCamera)))
        menu.addItem(.separator())
        menu.addItem(action("Settings…", #selector(openSettings)))
        menu.addItem(.separator())
        menu.addItem(action("Quit QRSCAN", #selector(quit)))
        item.menu = menu
        statusItem = item
        if !UserDefaults.standard.bool(forKey: "hasLaunched") || model.shortcutFailed {
            openSettings()
            UserDefaults.standard.set(true, forKey: "hasLaunched")
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard model != nil else { return false }
        openSettings()
        return true
    }

    private func action(_ title: String, _ selector: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func scan() { model.scanScreen() }
    @objc private func quit() { NSApplication.shared.terminate(nil) }

    @objc private func openSettings() {
        if settingsWindow == nil {
            settingsWindow = makeWindow(title: "QRSCAN Settings", view: SettingsView(model: model))
        }
        present(settingsWindow!)
    }

    @objc private func openCamera() {
        if cameraWindow == nil {
            cameraWindow = makeWindow(title: "Camera Scan", view:
                VStack(spacing: 16) {
                    Image(systemName: "camera.viewfinder").font(.system(size: 36)).foregroundStyle(.secondary)
                    Text("Camera scanning is coming in milestone 4").font(.headline)
                    Text("For now, use Scan Screen to check QR detection on your displays. Your camera has not been started.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding(32).frame(width: 420, height: 200))
        }
        present(cameraWindow!)
    }

    private func makeWindow<Content: View>(title: String, view: Content) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = title
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    private func present(_ window: NSWindow) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
