import SwiftUI

struct AboutSettings: View {
    @ObservedObject var updates: UpdateChecker
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("QRSCAN").font(.title2.bold())
                        Text("\(updates.feed.version) (\(updates.feed.build)) · \(updates.previewBuild ? "Preview" : "Stable")")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(updates.status == .checking ? "Checking…" : "Check for Updates…") { updates.check() }
                        .disabled(updates.status == .checking)
                        .controlSize(.large).scanControl()
                }

                if let notice = updates.notice {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("QRSCAN \(notice.version) is available").font(.headline)
                        Text(verbatim: notice.notes).textSelection(.enabled)
                        Text("Quit QRSCAN before replacing it in Applications. Eject the DMG and reopen the app.")
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("View Release") { openURL(notice.releaseURL) }.scanControl(selected: true)
                            Button("Remind Me Later") { updates.dismiss(skip: false) }
                            Button("Skip This Version") { updates.dismiss(skip: true) }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                if let message { Text(message).fixedSize(horizontal: false, vertical: true) }

                VStack(alignment: .leading, spacing: 10) {
                    Toggle(isOn: Binding(get: { updates.automatic }, set: { updates.setAutomatic($0) })) {
                        Text("Check daily for updates").frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Toggle(isOn: Binding(get: { updates.previews }, set: { updates.setPreviews($0) })) {
                        Text("Include preview releases").frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Divider()
                    Text("Last successful check: \(updates.lastSuccess?.formatted(date: .abbreviated, time: .shortened) ?? "Never")")
                        .foregroundStyle(.secondary)
                }
                .toggleStyle(.switch).padding(14)
                .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))

                Text("Checks contact GitHub. Scans stay on your Mac with no saved images or history. Single web links open automatically.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Link("Release Notes ↗", destination: URL(string: "https://github.com/liziang0415/QRSCAN/releases")!)
            }
            .padding(.horizontal, 24).padding(.bottom, 20)
        }
    }

    private var message: String? {
        switch updates.status {
        case .idle, .checking: return nil
        case .current: return "You’re up to date for the selected channel and macOS version."
        case .invalid: return "Couldn’t verify release details. Try again later."
        case .unavailable: return "Couldn’t reach GitHub. Check your connection and try again."
        case .skipped: return "Version skipped. Check manually to see it again."
        case .later: return updates.automatic ? "We’ll remind you at the next daily check." : "Check again when you’re ready."
        }
    }
}
