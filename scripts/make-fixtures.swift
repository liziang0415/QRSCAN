import CoreImage
import AppKit
let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "/tmp/codex-qrscan-fixtures", isDirectory: true)
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
let context = CIContext()
func qr(_ text: String) -> CIImage {
    let filter = CIFilter(name: "CIQRCodeGenerator")!
    filter.setValue(Data(text.utf8), forKey: "inputMessage")
    let qr = filter.outputImage!.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
    let rect = qr.extent.insetBy(dx: -48, dy: -48)
    return qr.composited(over: CIImage(color: .white).cropped(to: rect))
}
func save(_ image: CIImage, _ name: String) {
    let cg = context.createCGImage(image, from: image.extent)!
    try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: outputDirectory.appendingPathComponent("qrscan-" + name + ".png"))
}
save(qr("https://example.com/qrscan-m2-smoke"), "url")
save(qr("QRSCAN milestone 2 • 你好"), "text")
let a = qr("https://example.com/first")
let b = qr("https://example.com/second").transformed(by: CGAffineTransform(translationX: a.extent.width + 80, y: 0))
let area = a.extent.union(b.extent)
save(a.composited(over: b).composited(over: CIImage(color: .white).cropped(to: area)), "multiple")
save(CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 900, height: 600)), "blank")
