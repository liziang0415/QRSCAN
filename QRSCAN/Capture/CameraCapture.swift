import AVFoundation
import CoreImage

enum CameraEvent: Sendable {
    case frame(CapturedFrame)
    case failure(String)
}

protocol CameraSource: Sendable {
    func frames() -> AsyncStream<CameraEvent>
    func stop()
}

/// Session ownership, frame decoding and all mutable state live on one serial queue.
final class CameraCapture: NSObject, CameraSource, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let queue = DispatchQueue(label: "QRSCAN.camera", qos: .userInitiated)
    private let context = CIContext()
    private var session: AVCaptureSession?
    private var output: AVCaptureVideoDataOutput?
    private var observers: [NSObjectProtocol] = []
    private var sink: AsyncStream<CameraEvent>.Continuation?
    private var lastFrame = 0.0
    private var watchdog: DispatchWorkItem?

    func frames() -> AsyncStream<CameraEvent> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            queue.async {
                self.teardown()
                self.sink = continuation
                self.configure()
            }
        }
    }

    func stop() { queue.async { self.teardown() } }

    private func teardown() {
        watchdog?.cancel()
        watchdog = nil
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        output?.setSampleBufferDelegate(nil, queue: nil)
        output = nil
        session?.stopRunning()
        session = nil
        sink?.finish()
        sink = nil
        lastFrame = 0
    }

    private func fail(_ message: String) {
        sink?.yield(.failure(message))
        teardown()
    }

    private func configure() {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified) else {
            fail("No built-in camera found. Check that your MacBook camera is available and try again.")
            return
        }
        let session = AVCaptureSession()
        let output = AVCaptureVideoDataOutput()
        guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            fail("Couldn’t access the camera. Close other camera apps and try again.")
            return
        }
        session.addInput(input)
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        guard session.canAddOutput(output) else {
            fail("Couldn’t start video. Check your camera and try again.")
            return
        }
        session.addOutput(output)
        if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
        self.session = session
        self.output = output
        output.setSampleBufferDelegate(self, queue: queue)
        let id = ObjectIdentifier(session)
        for (name, object) in [(AVCaptureSession.runtimeErrorNotification, session as AnyObject),
                               (AVCaptureSession.wasInterruptedNotification, session as AnyObject),
                               (AVCaptureDevice.wasDisconnectedNotification, device as AnyObject)] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) {
                [weak self] _ in
                self?.queue.async { [weak self] in
                    guard let self, let current = self.session, ObjectIdentifier(current) == id else { return }
                    self.fail("Camera interrupted. Check the camera or close other camera apps, then try again.")
                }
            })
        }
        session.startRunning()
        guard session.isRunning else {
            fail("Camera unavailable. Close other camera apps and try again.")
            return
        }
        armWatchdog()
    }

    private func armWatchdog() {
        watchdog?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.fail("No video received. Check that your camera is available and try again.")
        }
        watchdog = item
        queue.asyncAfter(deadline: .now() + 6, execute: item)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard output === self.output, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastFrame >= 1.0 / 15 else { return }
        lastFrame = now
        let source = CIImage(cvPixelBuffer: buffer)
        guard let image = context.createCGImage(source, from: source.extent) else { return }
        armWatchdog()
        do {
            let frame = try Self.analyze(image)
            sink?.yield(.frame(frame))
            // Stop accepting samples immediately. Stop the session after this delegate call returns.
            if !frame.codes.isEmpty {
                self.output?.setSampleBufferDelegate(nil, queue: nil)
                self.output = nil
                sink?.finish()
                sink = nil
                let current = session.map(ObjectIdentifier.init)
                queue.async {
                    if self.session.map(ObjectIdentifier.init) == current { self.teardown() }
                }
            }
        } catch {
            fail("Couldn’t read this frame. Try scanning again.")
        }
    }

    static func analyze(_ image: CGImage) throws -> CapturedFrame {
        CapturedFrame(id: UUID(), displayID: 0,
            displayBounds: CGRect(x: 0, y: 0, width: image.width, height: image.height),
            image: image, codes: try QRDetector().detect(in: image))
    }
}
