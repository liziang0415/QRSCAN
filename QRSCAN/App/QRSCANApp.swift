import AppKit
import SwiftUI
import Combine

@main
struct QRSCANApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene { Settings { EmptyView() } }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var cameraWindow: NSWindow?
    private var model: AppModel!
    private var picker: QRPicker?
    private var resultWindow: NSPanel?
    private var resultObservation: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hosted unit tests must not register shortcuts or alter app preferences.
        guard NSClassFromString("XCTestCase") == nil else { return }
        model = AppModel()
        model.showSettings = { [weak self] in self?.openSettings() }
        resultObservation = model.scanner.$presentation.sink { [weak self] result in
            self?.showResult(result)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(cancelScan),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "qrcode.viewfinder", accessibilityDescription: "QRSCAN")
        let menu = NSMenu()
        menu.addItem(action("Scan Screen", #selector(scan)))
        menu.addItem(action("Cancel Scan", #selector(cancelCurrentScan)))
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
    @objc private func cancelScan() { model.scanner.cancel() }
    @objc private func cancelCurrentScan() {
        model.camera.pause()
        cancelScan()
    }
    @objc private func quit() { NSApplication.shared.terminate(nil) }

    private func showResult(_ result: ScanPresentation?) {
        picker?.close()
        picker = nil
        resultWindow?.orderOut(nil)
        resultWindow?.delegate = nil
        resultWindow = nil
        guard let result else { return }
        if result.kind == .multiple, let batch = model.scanner.pendingBatch {
            let picker = QRPicker(batch: batch, choose: { [weak self] in self?.model.scanner.choose($0) },
                                  cancel: { [weak self] in self?.cancelScan() })
            self.picker = picker
            if picker.show() { return }
            self.picker = nil
            showResult(ScanPresentation(kind: .failure, title: "Display layout changed",
                                        message: "Scan again to use the current displays."))
            return
        }
        let panel = NSPanel(contentViewController: NSHostingController(rootView:
            ScanResultView(result: result, close: { [weak self] in self?.model.scanner.dismiss() },
                retry: { [weak self] in
                    self?.model.scanner.dismiss()
                    self?.scan()
                })))
        panel.title = result.title
        panel.styleMask = [.titled, .closable, .utilityWindow]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.delegate = self
        panel.center()
        resultWindow = panel
        if result.kind == .notice {
            panel.orderFrontRegardless() // Brief feedback without stealing focus.
        } else {
            present(panel)
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === cameraWindow {
            model.camera.reset()
            model.permissions.refresh()
        } else if window === resultWindow {
            model.scanner.dismiss()
        }
    }

    func applicationDidResignActive(_ notification: Notification) {
        if picker != nil { cancelScan() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.camera.reset()
        model?.scanner.cancel()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        if notification.object as? NSWindow === cameraWindow { model.camera.pause() }
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            settingsWindow = makeWindow(title: "QRSCAN Settings", view: SettingsView(model: model))
        }
        present(settingsWindow!)
    }

    @objc private func openCamera() {
        if cameraWindow == nil {
            let view = CameraView(camera: model.camera, close: { [weak self] in self?.cameraWindow?.close() })
            let window = CameraWindow(contentViewController: NSHostingController(rootView: view))
            window.camera = model.camera
            window.title = "Camera Scan"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            cameraWindow = window
        }
        present(cameraWindow!)
        if model.camera.phase == .idle { model.camera.start() }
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
