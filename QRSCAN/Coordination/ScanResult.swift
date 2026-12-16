import Foundation
import CoreGraphics

// CGImage is immutable; frames are only read after leaving the capture actor.
struct CapturedFrame: @unchecked Sendable {
    let id: UUID
    let displayID: CGDirectDisplayID
    let displayBounds: CGRect // ScreenCaptureKit/Quartz screen points
    let image: CGImage
    let codes: [DetectedQRCode]
}

struct ScanBatch: Sendable {
    let frames: [CapturedFrame]
    var codes: [DetectedQRCode] { frames.flatMap(\.codes) }
}

struct ScanPresentation: Equatable {
    enum Kind { case notice, text, multiple, failure, opened }
    let kind: Kind
    let title: String
    let message: String
    var payload: String? = nil
}

struct ResultRouter {
    enum Route: Equatable {
        case none
        case web(URL)
        case text(String)
        case multiple(Int)
    }

    func route(_ codes: [DetectedQRCode]) -> Route {
        guard !codes.isEmpty else { return .none }
        guard codes.count == 1 else { return .multiple(codes.count) }
        let payload = codes[0].payload
        guard let url = webURL(payload) else { return .text(payload) }
        return .web(url)
    }

    func perform(_ code: DetectedQRCode, openURL: (URL) -> Bool) -> ScanPresentation {
        guard case .web(let url) = route([code]) else {
            return ScanPresentation(kind: .text, title: "QR content",
                message: "QR content is ready to copy.", payload: code.payload)
        }
        guard openURL(url) else {
            return ScanPresentation(kind: .failure, title: "Couldn’t open the browser.",
                message: "Copy the link or check your default browser and scan again.", payload: code.payload)
        }
        return ScanPresentation(kind: .opened, title: "Opened QR link in your default browser.",
                                message: url.host ?? "")
    }

    func webURL(_ payload: String) -> URL? {
        // Never repair malformed input into an automatically opened URL.
        guard payload.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters)) == nil,
              let url = URL(string: payload, encodingInvalidCharacters: false),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.user == nil, components.password == nil,
              components.port.map({ (1...65535).contains($0) }) ?? true else { return nil }
        return url
    }
}
