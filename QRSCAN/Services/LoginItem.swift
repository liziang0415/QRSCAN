import ServiceManagement
import Combine

@MainActor
final class LoginItem: ObservableObject {
    @Published private(set) var status: SMAppService.Status = .notRegistered
    @Published private(set) var error: String?
    private let read: () -> SMAppService.Status
    private let change: (Bool) throws -> Void

    init(read: @escaping () -> SMAppService.Status = { SMAppService.mainApp.status },
         change: @escaping (Bool) throws -> Void = { enabled in
             if enabled { try SMAppService.mainApp.register() }
             else { try SMAppService.mainApp.unregister() }
         }) {
        self.read = read
        self.change = change
        refresh()
    }

    var requested: Bool { status == .enabled || status == .requiresApproval }

    func refresh() { status = read() }

    func set(_ enabled: Bool) {
        refresh()
        guard enabled != requested else { return }
        do {
            try change(enabled)
            error = nil
        } catch {
            self.error = "Couldn’t update login items. Try running QRSCAN from Applications and check Login Items in System Settings."
        }
        refresh()
    }

    func openSettings() { SMAppService.openSystemSettingsLoginItems() }
}
