import SwiftUI
import AppKit

struct CameraView: View {
    @ObservedObject var camera: CameraModel
    let close: () -> Void
    @State private var copied = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color(nsColor: .underPageBackgroundColor)
                if let frame = camera.frame {
                    GeometryReader { proxy in
                        let area = CameraGeometry.fit(image: frame.displayBounds.size, in: proxy.size)
                        Image(decorative: frame.image, scale: 1)
                            .resizable().frame(width: area.width, height: area.height)
                            .position(x: area.midX, y: area.midY)
                        ForEach(Array(camera.choices.enumerated()), id: \.element.index) { i, choice in
                            let rect = CameraGeometry.target(choice, in: area)
                            let active = camera.focused == i
                            Button { camera.choose(choice) } label: {
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(active ? Color.yellow : Color.white, lineWidth: active ? 4 : 2)
                                    .overlay(alignment: .topLeading) {
                                        Text("\(i + 1)").bold().padding(4).foregroundStyle(.black)
                                            .background(active ? Color.yellow : Color.white)
                                    }
                                    .shadow(radius: 2)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                            .accessibilityLabel("QR code \(i + 1) of \(camera.choices.count), \(choice.preview)")
                            .accessibilityAddTraits(active ? .isSelected : [])
                            .accessibilityHint("Select this code")
                            .onHover { if $0 { camera.focus(i) } }
                        }
                    }
                } else {
                    switch camera.phase {
                    case .requesting, .live: ProgressView("Starting camera…")
                    case .denied:
                        ContentUnavailableView("Camera access needed", systemImage: "camera",
                            description: Text("Allow QRSCAN in Privacy & Security → Camera, then try again."))
                    case .failed(let reason):
                        ContentUnavailableView("Camera unavailable", systemImage: "camera",
                            description: Text(reason))
                    default:
                        ContentUnavailableView("Camera paused", systemImage: "pause.circle")
                    }
                }
            }.frame(width: 640, height: 360)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    switch camera.phase {
                    case .live, .requesting: Text("Hold a QR code in view. Web links open automatically.")
                    case .selecting:
                        Text("Choose a code with the mouse or Tab and Return.").font(.headline)
                        Text(verbatim: camera.choices[camera.focused].preview).lineLimit(1)
                    case .result(let result):
                        Text(result.title).font(.headline)
                        if let payload = result.payload {
                            ScrollView { Text(verbatim: payload).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                                .frame(height: 44)
                        } else { Text(result.message).lineLimit(1) }
                    case .denied:
                        Button("Open Camera Settings") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
                        }
                    default: Text("Camera off").foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if case .result(let result) = camera.phase, let payload = result.payload {
                    Button(copied ? "Copied" : "Copy") {
                        NSPasteboard.general.clearContents()
                        copied = NSPasteboard.general.setString(payload, forType: .string)
                    }.keyboardShortcut("c", modifiers: [.command, .shift])
                }
                if camera.phase == .live || camera.phase == .requesting || camera.phase == .selecting {
                    Button("Cancel") { camera.pause() }.keyboardShortcut(.cancelAction)
                } else {
                    Button("Close", action: close).keyboardShortcut(.cancelAction)
                    Button("Scan Again") { copied = false; camera.start() }
                        .buttonStyle(.borderedProminent).keyboardShortcut("r", modifiers: .command)
                }
            }.padding(.horizontal, 18).frame(width: 640, height: 104)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

final class CameraWindow: NSWindow {
    weak var camera: CameraModel?

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let camera, camera.phase == .selecting {
            let count = camera.choices.count
            switch event.keyCode {
            case 48:
                camera.focus((camera.focused + (event.modifierFlags.contains(.shift) ? count - 1 : 1)) % count)
                return
            case 36, 76:
                camera.choose(camera.choices[camera.focused])
                return
            case 53:
                camera.pause()
                return
            default: break
            }
        }
        super.sendEvent(event)
    }
}

enum CameraGeometry {
    static func fit(image: CGSize, in size: CGSize) -> CGRect {
        let scale = min(size.width / image.width, size.height / image.height)
        let width = image.width * scale, height = image.height * scale
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }

    static func target(_ choice: QRChoice, in area: CGRect) -> CGRect {
        var rect = choice.rect(in: area)
        rect.origin.y = area.minY + (1 - choice.bounds.maxY) * area.height
        return rect
    }
}
