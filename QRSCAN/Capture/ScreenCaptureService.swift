import ScreenCaptureKit
import CoreGraphics

/// Capture and synchronous Vision work are isolated from the UI actor.
actor ScreenCaptureService {
    func scan() async throws -> ScanBatch {
        try Task.checkCancellation()
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard !content.displays.isEmpty else { throw CaptureError.noDisplays }
        let ownApps = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        var frames: [CapturedFrame] = []
        // Aggregate every display before routing. Any failure discards partial results.
        for display in content.displays {
            try Task.checkCancellation()
            let filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])
            let configuration = SCStreamConfiguration()
            configuration.width = CGDisplayPixelsWide(display.displayID)
            configuration.height = CGDisplayPixelsHigh(display.displayID)
            configuration.showsCursor = false
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
            try Task.checkCancellation()
            let codes = try QRDetector().detect(in: image)
            try Task.checkCancellation()
            frames.append(CapturedFrame(id: UUID(), displayID: display.displayID,
                displayBounds: display.frame, image: image, codes: codes))
        }
        return ScanBatch(frames: frames)
    }

    enum CaptureError: LocalizedError {
        case noDisplays
        var errorDescription: String? { "No displays are available to capture." }
    }
}
