import AppKit
import AVFoundation

@MainActor
final class PermissionService: ObservableObject {
    @Published private(set) var screenGranted = false
    @Published private(set) var cameraAuthorization: AVAuthorizationStatus = .notDetermined
    private let checkScreen: () -> Bool
    private let askScreen: () -> Void
    private let checkCamera: () -> AVAuthorizationStatus
    private var requestedScreen = false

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
        screenGranted = checkScreen()
        if screenGranted { requestedScreen = false }
        cameraAuthorization = checkCamera()
    }

    func requestScreen(explicit: Bool = true) {
        guard !screenGranted, explicit || !requestedScreen else { return }
        requestedScreen = true
        askScreen()
        refresh()
    }

    func openScreenSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }
}
