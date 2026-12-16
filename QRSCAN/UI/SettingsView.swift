import AppKit
import SwiftUI

private extension SettingsPage {
    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .permissions: return "hand.raised"
        case .about: return "info.circle"
        }
    }
}

final class SettingsWindow: NSWindow {
    weak var model: AppModel?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if model?.record(event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        if model?.record(event) == true { return }
        super.sendEvent(event)
    }

    override func resignKey() {
        model?.stopRecording()
        super.resignKey()
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    let openCamera: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ForEach(SettingsPage.allCases, id: \.self) { page in
                    Button { model.page = page } label: {
                        Label(page.rawValue, systemImage: page.symbol)
                            .fontWeight(model.page == page ? .semibold : .regular)
                            .frame(minWidth: 100)
                    }
                    .scanControl(selected: model.page == page)
                    .accessibilityAddTraits(model.page == page ? .isSelected : [])
                }
            }
            .controlSize(.large)
            .controlGroup()
            .padding(.vertical, 16)

            switch model.page {
            case .general: GeneralSettings(model: model, login: model.login)
            case .permissions:
                PermissionSettings(permissions: model.permissions, scan: model.scanScreen, openCamera: openCamera)
            case .about: AboutSettings()
            }
        }
        .frame(width: 500, height: 372, alignment: .top)
        .background(WindowBackdrop())
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.login.refresh()
        }
    }
}

private struct GeneralSettings: View {
    @ObservedObject var model: AppModel
    @ObservedObject var login: LoginItem

    var body: some View {
        Form {
            Section {
                LabeledContent("Scan Screen") {
                    Button {
                        if model.recording { model.stopRecording() }
                        else { model.beginRecording() }
                    } label: {
                        Text(model.recording ? "Press keys…" : model.shortcut.label)
                            .font(.body.weight(.medium)).frame(minWidth: 98)
                    }
                    .controlSize(.large)
                    .scanControl()
                    .accessibilityLabel(model.recording ? "Cancel recording" : "Record screen shortcut")
                    .accessibilityValue(model.recording ? "Press keys" : model.shortcut.spokenLabel)
                    .keyboardShortcut("r", modifiers: .command)
                    .help("Record a shortcut (⌘R)")
                }
                HStack {
                    Text(model.recording ? "Press Escape to cancel." : "Works from any app.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset to Default") { model.applyShortcut(Shortcut()) }
                        .disabled(model.recording || (model.shortcut == Shortcut() && model.shortcutError == nil))
                }
                if let error = model.recording ? model.recordingHint : model.shortcutError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("Keyboard Shortcut")
            } footer: {
                Text("Click the shortcut or press ⌘R. Use Control or Command with a letter (US key position).")
            }
            Section {
                Toggle("Launch QRSCAN at login", isOn: Binding(get: { login.requested }, set: { login.set($0) }))
                    .toggleStyle(.switch)
                if login.status == .requiresApproval || login.error != nil {
                    Text(login.error ?? "Approve QRSCAN in Login Items to finish setup.")
                    Button("Open Login Items") { login.openSettings() }
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
}

private struct PermissionSettings: View {
    @ObservedObject var permissions: PermissionService
    let scan: () -> Void
    let openCamera: () -> Void

    var body: some View {
        Form {
            Section {
                permission("Screen Recording", icon: "display",
                           status: permissions.screenGranted ? "Allowed" : "Not allowed",
                           purpose: "Find QR codes on your displays.") {
                    if permissions.screenGranted {
                        if permissions.retryScreen { Button("Try Again", action: scan) }
                    } else if permissions.requestedScreen {
                        Button("Open System Settings", action: permissions.openScreenSettings)
                    } else {
                        Button("Allow Access") { permissions.requestScreen() }
                    }
                }
                permission("Camera", icon: "camera", status: permissions.cameraStatus,
                           purpose: permissions.cameraAuthorization == .restricted
                             ? "Camera access is restricted on this Mac." : "Scan a printed code or another screen.") {
                    switch permissions.cameraAuthorization {
                    case .notDetermined: Button("Camera Scan…", action: openCamera)
                    case .denied: Button("Open System Settings", action: permissions.openCameraSettings)
                    case .authorized where permissions.retryCamera: Button("Try Again", action: openCamera)
                    default: EmptyView()
                    }
                }
            } footer: {
                Text("Access updates when you return here. If macOS asks, quit and reopen QRSCAN before trying again.")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }

    private func permission<Actions: View>(_ name: String, icon: String, status: String,
                                          purpose: String, @ViewBuilder actions: () -> Actions) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon).font(.title2).foregroundStyle(Color.accentColor)
                .frame(width: 26).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.headline)
                Text(purpose).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Text(status).font(.callout.weight(.medium))
            }.accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            actions().fixedSize().accessibilityHint("For \(name)")
        }
        .padding(.vertical, 5)
    }
}

private struct AboutSettings: View {
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    private let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 88, height: 88)
                .accessibilityHidden(true)
            Text("QRSCAN").font(.title.bold())
            Text("Version \(version) (\(build)) · Preview").foregroundStyle(.secondary)
            Text("Scans run on this Mac. QRSCAN saves no images or scan history. A single web link opens in your default browser.")
                .multilineTextAlignment(.center).frame(width: 350).padding(.vertical, 6)
            Link(destination: URL(string: "https://github.com/liziang0415/QRSCAN/releases")!) {
                Label("Release Notes", systemImage: "arrow.up.right")
            }
            .controlSize(.large)
            .scanControl()
        }
        .padding(.top, 8)
    }
}
