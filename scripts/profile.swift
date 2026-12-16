import CoreImage
import Foundation

// Run optimized, with the production detector. No permission prompts or user data.
@main
struct Profile {
    static func main() throws {
        let context = CIContext()
        let generator = CIFilter(name: "CIQRCodeGenerator")!
        generator.setValue(Data("https://example.com/profile".utf8), forKey: "inputMessage")
        let qr = generator.outputImage!.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        for (width, height, includeQR) in [(2880, 1800, true), (1280, 720, true), (1280, 720, false)] {
            let rect = CGRect(x: 0, y: 0, width: width, height: height)
            let background = CIImage(color: .white).cropped(to: rect)
            let input = includeQR ? qr.transformed(by: CGAffineTransform(translationX: 150, y: 120))
                .composited(over: background) : background
            let image = context.createCGImage(input, from: rect)!
            let detector = QRDetector()
            let warmup = try detector.detect(in: image)
            precondition(warmup.count == (includeQR ? 1 : 0))
            var times = [Double]()
            let cpu = clock()
            for _ in 0..<60 {
                let start = ProcessInfo.processInfo.systemUptime
                try autoreleasepool {
                    let result = try detector.detect(in: image)
                    precondition(result.count == warmup.count)
                }
                times.append(1000 * (ProcessInfo.processInfo.systemUptime - start))
            }
            let cost = Double(clock() - cpu) * 1000 / Double(CLOCKS_PER_SEC) / Double(times.count)
            times.sort()
            print("\(width)x\(height), QR=\(includeQR)", String(format: "median %.2f ms, p95 %.2f ms, CPU %.2f ms/frame", times[29], times[56], cost))
        }

        let area = CGRect(x: 0, y: 0, width: 1280, height: 720)
        let video = CIImage(color: CIColor(red: 0.5, green: 0.5, blue: 0.5)).cropped(to: area)
        for baseline in [true, false] {
            var cadence = CameraCadence()
            var previews = 0, detections = 0
            let cpu = clock()
            for index in 0..<300 {
                guard let scheduled = cadence.sample(at: Double(index) / 30) else { continue }
                try autoreleasepool {
                    let image = context.createCGImage(video, from: area)!
                    let detect = baseline || scheduled
                    let frame = try CameraCapture.analyze(image, detect: detect)
                    precondition(frame.codes.isEmpty)
                    previews += 1
                    if detect { detections += 1 }
                }
            }
            let cost = Double(clock() - cpu) * 1000 / Double(CLOCKS_PER_SEC)
            print("10 simulated seconds, \(previews) previews, \(detections) detections,", String(format: "%.1f ms CPU", cost))
        }
    }
}
