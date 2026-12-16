import SwiftUI

struct WelcomeView: View {
    @ObservedObject var model: AppModel
    let screen: () -> Void
    let camera: () -> Void
    let later: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 76, height: 76)
                .accessibilityHidden(true)
            Text("Welcome to QRSCAN").font(.title.bold())
            Label("Find QRSCAN in your menu bar.", systemImage: "qrcode.viewfinder")
                .foregroundStyle(.secondary)
            VStack(spacing: 10) {
                choice("Scan Screen", icon: "display", detail: "Read a QR code on your Mac.",
                       shortcut: model.shortcutError == nil ? model.shortcut.label : nil, action: screen)
                choice("Camera Scan", icon: "camera", detail: "Use your camera for a phone or printed code.",
                       shortcut: nil, action: camera)
            }.controlGroup().padding(.vertical, 6)
            Text("Choose a mode to request access.\nA single web link opens automatically.")
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.secondary)
            if let error = model.shortcutError { Text(error).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            Button("Set Up Later", action: later).keyboardShortcut(.cancelAction)
        }
        .padding(26).frame(width: 460).fixedSize(horizontal: false, vertical: true)
        .background(WindowBackdrop())
    }

    private func choice(_ name: String, icon: String, detail: String, shortcut: String?,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title2).frame(width: 28).foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 3) {
                    Text(name).font(.headline)
                    Text(detail).foregroundStyle(.secondary)
                }
                Spacer()
                if let shortcut { Text(shortcut).foregroundStyle(.secondary) }
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(10).contentShape(Rectangle())
        }
        .buttonBorderShape(.roundedRectangle(radius: 18))
        .scanControl()
    }
}
