import ScreenCaptureKit
import CoreGraphics

/// Actor keeps Vision's synchronous work off the UI actor. Frames stay in memory.
actor ScreenCaptureService {
    struct Report: Sendable {
        let displays: Int
        let codes: Int
    }

    func diagnose() async throws -> Report {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard !content.displays.isEmpty else { throw CaptureError.noDisplays }
        var count = 0
        for display in content.displays {
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let configuration = SCStreamConfiguration()
            configuration.width = CGDisplayPixelsWide(display.displayID)
            configuration.height = CGDisplayPixelsHigh(display.displayID)
            configuration.showsCursor = false
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
            count += try QRDetector().detect(in: image).count
        }
        return Report(displays: content.displays.count, codes: count)
    }

    enum CaptureError: LocalizedError {
        case noDisplays
        var errorDescription: String? { "No displays are available to capture." }
    }
}
