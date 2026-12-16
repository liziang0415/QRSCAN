import AppKit
import AVFoundation

@MainActor
final class PermissionService: ObservableObject {
    @Published private(set) var screenGranted = false
    @Published private(set) var cameraAuthorization: AVAuthorizationStatus = .notDetermined
    private let checkScreen: () -> Bool
    private let askScreen: () -> Void
    private let checkCamera: () -> AVAuthorizationStatus
    @Published private(set) var requestedScreen = false
    @Published private(set) var retryScreen = false
    @Published private(set) var retryCamera = false

    init(checkScreen: @escaping () -> Bool = { CGPreflightScreenCaptureAccess() },
         askScreen: @escaping () -> Void = { _ = CGRequestScreenCaptureAccess() },
         checkCamera: @escaping () -> AVAuthorizationStatus = { AVCaptureDevice.authorizationStatus(for: .video) }) {
        self.checkScreen = checkScreen
        self.askScreen = askScreen
        self.checkCamera = checkCamera
        refresh()
    }

    var cameraStatus: String {
        switch cameraAuthorization {
        case .authorized: return "Allowed"
        case .denied: return "Denied"
        case .restricted: return "Restricted"
        case .notDetermined: return "Not requested"
        @unknown default: return "Unknown"
        }
    }

    func refresh() {
        let wasGranted = screenGranted
        screenGranted = checkScreen()
        if requestedScreen || (wasGranted && !screenGranted) { retryScreen = true }
        if screenGranted { requestedScreen = false }
        let previous = cameraAuthorization
        cameraAuthorization = checkCamera()
        if cameraAuthorization == .denied || (previous == .authorized && cameraAuthorization != .authorized) {
            retryCamera = true
        }
    }

    func requestScreen(explicit: Bool = true) {
        guard !screenGranted, explicit || !requestedScreen else { return }
        requestedScreen = true
        askScreen()
        refresh()
    }

    func didStartScreen() { retryScreen = false }
    func didStartCamera() { retryCamera = false }

    func openCameraSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
    }

    func openScreenSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }
}
