import AVFoundation
import Combine

@MainActor
final class CameraModel: ObservableObject {
    enum Phase: Equatable {
        case idle, requesting, live, selecting, paused, denied, failed(String), result(ScanPresentation)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var frame: CapturedFrame?
    @Published private(set) var choices: [QRChoice] = []
    @Published private(set) var focused = 0
    private var run: Task<Void, Never>?
    private let source: CameraSource
    private let authorize: () async -> Bool
    private let openURL: (URL) -> Bool
    var canStart: () -> Bool = { true }

    init(source: CameraSource = CameraCapture(), authorize: @escaping () async -> Bool = {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
    }, openURL: @escaping (URL) -> Bool) {
        self.source = source
        self.authorize = authorize
        self.openURL = openURL
    }

    func start() {
        guard run == nil, phase != .selecting else { return }
        reset()
        guard canStart() else {
            phase = .failed("Finish your screen scan first, then try again.")
            return
        }
        phase = .requesting
        run = Task { [weak self, authorize, source] in
            let granted = await authorize()
            guard !Task.isCancelled else { return }
            guard granted else {
                self?.phase = .denied
                self?.run = nil
                return
            }
            self?.phase = .live
            for await event in source.frames() {
                guard !Task.isCancelled, let self else { return }
                switch event {
                case .failure(let message):
                    self.reset()
                    self.phase = .failed(message)
                    return
                case .frame(let frame):
                    self.frame = frame
                    guard !frame.codes.isEmpty else { continue }
                    self.stopFeed()
                    if frame.codes.count == 1 {
                        self.finish(frame.codes[0])
                    } else {
                        self.choices = QRChoice.ordered(in: ScanBatch(frames: [frame]))
                        self.phase = .selecting
                    }
                    return
                }
            }
            if !Task.isCancelled {
                self?.reset()
                self?.phase = .failed("Camera stopped. Try scanning again.")
            }
        }
    }

    func focus(_ index: Int) {
        guard phase == .selecting, choices.indices.contains(index) else { return }
        focused = index
    }

    func choose(_ choice: QRChoice) {
        guard phase == .selecting, let frame, frame.id == choice.frameID,
              frame.codes.indices.contains(choice.index) else { return }
        finish(frame.codes[choice.index])
    }

    private func finish(_ code: DetectedQRCode) {
        phase = .paused
        choices = []
        let result = ResultRouter().perform(code, openURL: openURL)
        phase = .result(result)
    }

    func accessRevoked() {
        reset()
        phase = .denied
    }

    func pause() {
        guard phase != .idle else { return }
        reset()
        phase = .paused
    }

    private func stopFeed() {
        run?.cancel()
        run = nil
        source.stop()
    }

    func reset() {
        stopFeed()
        frame = nil
        choices = []
        focused = 0
        phase = .idle
    }
}
