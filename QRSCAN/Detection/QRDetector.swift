import CoreGraphics
import Vision

struct DetectedQRCode: Sendable {
    let payload: String
    let bounds: CGRect
}

struct QRDetector {
    func detect(in image: CGImage) throws -> [DetectedQRCode] {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        return (request.results ?? []).compactMap { observation in
            guard let payload = observation.payloadStringValue else { return nil }
            return DetectedQRCode(payload: payload, bounds: observation.boundingBox)
        }
    }
}
