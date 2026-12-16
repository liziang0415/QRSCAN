import SwiftUI
import AppKit

struct ScanResultView: View {
    let result: ScanPresentation
    let close: () -> Void
    let retry: () -> Void
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(result.title).font(.title2.weight(.semibold))
            Text(result.message).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let payload = result.payload {
                ScrollView {
                    Text(verbatim: payload)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .frame(height: 180)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .accessibilityLabel("Decoded QR content")
                Button(copied ? "Copied" : "Copy") {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.setString(payload, forType: .string)
                }.keyboardShortcut("c", modifiers: [.command, .shift])
            }
            HStack {
                if result.kind != .notice {
                    Button("Scan Again", action: retry).keyboardShortcut("r", modifiers: .command)
                }
                Spacer()
                Button("Close", action: close).keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(width: 440)
    }
}
