import Foundation
import Combine

@MainActor
final class ScanCoordinator: ObservableObject {
    @Published private(set) var scanning = false
    @Published private(set) var status = "Ready to scan."
    @Published private(set) var presentation: ScanPresentation?
    // M3 will use the images and per-display code bounds. Release on dismissal.
    private(set) var pendingBatch: ScanBatch?
    private var sessionID: UUID?
    private var task: Task<Void, Never>?
    private var timeoutTask: Task<Void, Never>?
    private var noticeTask: Task<Void, Never>?
    private let capture: @Sendable () async throws -> ScanBatch
    private let openURL: (URL) -> Bool
    private let timeoutNanoseconds: UInt64

    init(timeoutNanoseconds: UInt64 = 20_000_000_000,
         capture: @escaping @Sendable () async throws -> ScanBatch,
         openURL: @escaping (URL) -> Bool) {
        self.capture = capture
        self.openURL = openURL
        self.timeoutNanoseconds = timeoutNanoseconds
    }

    var canStart: Bool { !scanning && (presentation == nil || presentation?.kind == .notice) }

    func start() {
        guard canStart else { return }
        dismiss()
        let id = UUID()
        sessionID = id
        scanning = true
        status = "Scanning connected displays…"
        let capture = capture
        task = Task { [weak self] in
            do {
                let batch = try await capture()
                guard !Task.isCancelled else { return }
                self?.complete(batch, session: id)
            } catch {
                guard !Task.isCancelled else { return }
                self?.fail(session: id, message: "Could not scan every display. No links were opened. Check screen-recording permission and connected displays, then retry.")
            }
        }
        let timeout = timeoutNanoseconds
        timeoutTask = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: timeout) } catch { return }
            self?.fail(session: id, message: "The scan timed out. No links were opened. Try again after checking screen-recording permission.")
        }
    }

    func cancel() {
        guard scanning || presentation != nil else { return }
        clearSession()
        dismiss()
        status = "Scan cancelled."
    }

    func dismiss() {
        noticeTask?.cancel()
        noticeTask = nil
        pendingBatch = nil
        presentation = nil
    }

    private func clearSession() {
        sessionID = nil // Invalidate before any external action or late callback.
        task?.cancel()
        timeoutTask?.cancel()
        task = nil
        timeoutTask = nil
        scanning = false
    }

    private func fail(session: UUID, message: String) {
        guard sessionID == session else { return }
        clearSession()
        pendingBatch = nil
        status = "Scan failed."
        presentation = ScanPresentation(kind: .failure, title: "Couldn’t scan the screen", message: message)
    }

    private func complete(_ batch: ScanBatch, session: UUID) {
        guard sessionID == session else { return }
        clearSession() // A session can consume an action only once.
        switch ResultRouter().route(batch.codes) {
        case .none:
            status = "No QR code found."
            presentation = ScanPresentation(kind: .notice, title: status, message: "Try a larger, clearer code.")
            noticeTask = Task { [weak self] in
                do { try await Task.sleep(nanoseconds: 3_000_000_000) } catch { return }
                self?.dismiss()
            }
        case .web(let url):
            if openURL(url) {
                status = "Opened QR link in your default browser."
            } else {
                status = "Couldn’t open the browser."
                presentation = ScanPresentation(kind: .failure, title: status,
                    message: "Copy the link below, or check your default browser and scan again.", payload: batch.codes[0].payload)
            }
        case .text(let payload):
            status = "QR content is ready to copy."
            presentation = ScanPresentation(kind: .text, title: "QR content", message: "This code wasn’t opened as a web link.", payload: payload)
        case .multiple(let count):
            pendingBatch = batch
            status = "Found \(count) QR codes."
            presentation = ScanPresentation(kind: .multiple, title: status,
                message: "Nothing was opened. Move unwanted codes off screen and scan again. Visual selection is coming in milestone 3.")
        }
    }
}
