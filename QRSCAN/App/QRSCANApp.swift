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
    private var welcomeWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var cameraWindow: NSWindow?
    private var model: AppModel!
    private var picker: QRPicker?
    private var resultWindow: NSPanel?
    private var scanObservation: AnyCancellable?
    private var cameraObservation: AnyCancellable?
    private var updateObservation: AnyCancellable?
    private var resultObservation: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hosted unit tests must not register shortcuts or alter app preferences.
        guard NSClassFromString("XCTestCase") == nil else { return }
        model = AppModel()
        model.lifecycle.accessNeeded = { [weak self] in self?.showPermissions() }
        cameraObservation = model.camera.$phase.sink { [weak self] phase in
            guard let self else { return }
            if phase == .live {
                model.permissions.refresh()
                model.permissions.didStartCamera()
            } else if phase == .denied {
                model.permissions.refresh()
            }
        }
        resultObservation = model.scanner.$presentation.sink { [weak self] result in
            self?.showResult(result)
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "qrcode.viewfinder", accessibilityDescription: "QRSCAN")
        let menu = NSMenu()
        let scanItem = action("Scan Screen", #selector(scan))
        scanObservation = model.scanner.$scanning.sink { [weak self] scanning in
            if scanning { self?.welcomeWindow?.close() }
            scanItem.title = scanning ? "Scanning…" : "Scan Screen"
            scanItem.action = scanning ? nil : #selector(AppDelegate.scan)
        }
        menu.addItem(scanItem)
        menu.addItem(action("Cancel Scan", #selector(cancelCurrentScan)))
        menu.addItem(action("Camera Scan…", #selector(openCamera)))
        menu.addItem(.separator())
        menu.addItem(action("Settings…", #selector(openSettings)))
        let checkItem = action("Check for Updates…", #selector(checkUpdates))
        updateObservation = model.updates.$notice.sink { [weak item] notice in
            checkItem.title = notice.map { "QRSCAN \($0.version) Available…" } ?? "Check for Updates…"
            let message = notice.map { "QRSCAN \($0.version) available" } ?? "QRSCAN"
            item?.button?.toolTip = message
            item?.button?.setAccessibilityLabel(message)
            item?.button?.imagePosition = .imageLeading
            item?.button?.title = notice == nil ? "" : "•"
        }
        menu.addItem(checkItem)
        model.updates.scheduleIfNeeded()
        menu.addItem(.separator())
        menu.addItem(action("Quit QRSCAN", #selector(quit)))
        item.menu = menu
        statusItem = item
        if model.takeFirstLaunch() {
            let view = WelcomeView(model: model, screen: { [weak self] in self?.scan() },
                camera: { [weak self] in self?.openCamera() },
                later: { [weak self] in self?.welcomeWindow?.close() })
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.titlebarAppearsTransparent = true
            window.title = "QRSCAN"
            window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            welcomeWindow = window
            present(window)
        } else if model.shortcutError != nil {
            openSettings()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard model != nil else { return false }
        if let welcomeWindow { present(welcomeWindow) } else { openSettings() }
        return true
    }

    private func action(_ title: String, _ selector: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func scan() {
        welcomeWindow?.close()
        model.scanScreen()
    }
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
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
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
        if window === welcomeWindow {
            welcomeWindow = nil
        } else if window === settingsWindow {
            model.stopRecording()
        } else if window === cameraWindow {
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

    @objc private func checkUpdates() {
        model.page = .about
        openSettings()
        if model.updates.notice == nil { model.updates.check() }
    }

    private func showPermissions() {
        model.page = .permissions
        openSettings()
    }

    @objc private func openSettings() {
        welcomeWindow?.close()
        model.permissions.refresh()
        model.login.refresh()
        if settingsWindow == nil {
            let view = SettingsView(model: model, openCamera: { [weak self] in self?.openCamera() })
            let window = SettingsWindow(contentViewController: NSHostingController(rootView: view))
            window.model = model
            window.titlebarAppearsTransparent = true
            window.title = "QRSCAN Settings"
            window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            settingsWindow = window
        }
        present(settingsWindow!)
    }

    @objc private func openCamera() {
        welcomeWindow?.close()
        if cameraWindow == nil {
            let view = CameraView(camera: model.camera, permissions: { [weak self] in self?.showPermissions() },
                                  close: { [weak self] in self?.cameraWindow?.close() })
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
        switch model.camera.phase {
        case .idle, .paused, .denied: model.camera.start()
        default: break
        }
    }

    private func present(_ window: NSWindow) {
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
