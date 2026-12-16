import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var login: LoginItem
    @ObservedObject var scanner: ScanCoordinator
    @ObservedObject var permissions: PermissionService
    @State private var draft: Shortcut

    init(model: AppModel) {
        self.model = model
        login = model.login
        scanner = model.scanner
        permissions = model.permissions
        _draft = State(initialValue: model.shortcut)
    }

    var body: some View {
        Form {
            Section("Screen scan shortcut") {
                Picker("Letter (US key position)", selection: $draft.key) {
                    ForEach(Shortcut.keys.keys.sorted(), id: \.self) { Text($0).tag($0) }
                }
                HStack {
                    Toggle("Control", isOn: $draft.control)
                    Toggle("Option", isOn: $draft.option)
                    Toggle("Shift", isOn: $draft.shift)
                    Toggle("Command", isOn: $draft.command)
                }.toggleStyle(.checkbox)
                Text("Include Control or Command. Works while other apps are active.")
                    .font(.caption).foregroundStyle(.secondary)
                HStack {
                    Button("Apply shortcut") { model.applyShortcut(draft) }
                        .disabled(!draft.isValid)
                    Button("Reset to default") { draft = Shortcut(); model.applyShortcut(draft) }
                }
                Text(model.shortcutStatus)
                    .foregroundStyle(model.shortcutFailed ? Color.red : Color.secondary)
                    .textSelection(.enabled)
            }
            Section("Startup") {
                Toggle("Launch QRSCAN at login", isOn: Binding(get: { login.requested }, set: { login.set($0) }))
                if login.status == .requiresApproval {
                    Text("Approve QRSCAN in Login Items to finish enabling startup.")
                }
                if let error = login.error { Text(error).foregroundStyle(.secondary) }
                if login.status == .requiresApproval || login.error != nil {
                    Button("Open Login Items") { login.openSettings() }
                }
            }
            Section("Permissions") {
                LabeledContent("Screen recording", value: permissions.screenGranted ? "Allowed" : "Not allowed")
                HStack {
                    Button("Allow screen access") { permissions.requestScreen() }
                        .disabled(permissions.screenGranted)
                    Button("Open System Settings") { permissions.openScreenSettings() }
                    Button("Refresh") { permissions.refresh() }
                }
                if !permissions.screenGranted {
                    Text("Allow screen access, then scan again. Quit and reopen QRSCAN if macOS requests a relaunch.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                LabeledContent("Camera", value: permissions.cameraStatus)
                Text(permissions.cameraAuthorization == .denied
                     ? "Allow QRSCAN in System Settings → Privacy & Security → Camera, then try again."
                     : "Choose Camera Scan from the menu bar to use the built-in camera.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Screen scanning") {
                Text(scanner.status).textSelection(.enabled)
                    .accessibilityLabel("Scan status: " + scanner.status)
                Button(scanner.scanning ? "Scanning…" : "Scan Screen") { model.scanScreen() }
                    .disabled(!scanner.canStart)
                if scanner.scanning {
                    Button("Cancel Scan") { scanner.cancel() }
                }
                Text("One web QR opens in your default browser. Other content is shown for copying. Images stay in memory and are discarded when results close.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 560, height: 690)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.lifecycle.refresh()
            login.refresh()
        }
    }
}
