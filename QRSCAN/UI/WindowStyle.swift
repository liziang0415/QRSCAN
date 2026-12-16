import SwiftUI

extension View {
    /// Keep a native material fallback for older systems and the Xcode 16 build.
    @ViewBuilder
    func scanControl(selected: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            if selected { self.buttonStyle(.glassProminent) }
            else { self.buttonStyle(.glass) }
        } else {
            legacyControl(selected: selected)
        }
        #else
        legacyControl(selected: selected)
        #endif
    }

    @ViewBuilder
    private func legacyControl(selected: Bool) -> some View {
        if selected { self.buttonStyle(.borderedProminent) }
        else { self.buttonStyle(.bordered) }
    }

    @ViewBuilder
    func controlGroup() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: 4) { self }
        } else { self }
        #else
        self
        #endif
    }
}

struct WindowBackdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            if !reduceTransparency {
                LinearGradient(colors: [.blue.opacity(0.17), .clear, .mint.opacity(0.11)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [.indigo.opacity(scheme == .dark ? 0.26 : 0.13), .clear],
                               center: .topTrailing, startRadius: 0, endRadius: 340)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
