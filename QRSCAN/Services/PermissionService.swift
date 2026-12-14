import AppKit
import AVFoundation

@MainActor
final class PermissionService: ObservableObject {
    @Published private(set) var screenGranted = false
    @Published private(set) var cameraStatus = "Not requested"

    init() { refresh() }

    func refresh() {
        screenGranted = CGPreflightScreenCaptureAccess()
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: cameraStatus = "Allowed"
        case .denied: cameraStatus = "Denied"
        case .restricted: cameraStatus = "Restricted"
        case .notDetermined: cameraStatus = "Not requested"
        @unknown default: cameraStatus = "Unknown"
        }
    }

    func requestScreen() {
        CGRequestScreenCaptureAccess()
        refresh()
    }

    func openScreenSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }
}
