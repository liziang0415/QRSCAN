import AppKit

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func render(_ file: String, _ w: Int, _ h: Int, _ scale: CGFloat, draw: () -> Void) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: scale, y: scale)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
}

func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

func icon() {
    let tile = box(100, 100, 824, 824, 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -19)
    shadow.shadowBlurRadius = 30
    shadow.shadowColor = color(0x102451).withAlphaComponent(0.38)
    shadow.set()
    color(0x152169).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [color(0x1497ff), color(0x3254df), color(0x21156b)])!.draw(in: tile, angle: -65)
    NSColor.white.set()
    for (x,y) in [(277,567),(567,567),(277,277)] {
        let marker = box(CGFloat(x), CGFloat(y), 180, 180, 35)
        marker.lineWidth = 48
        marker.stroke()
        box(CGFloat(x+55), CGFloat(y+55), 70, 70, 10).fill()
    }
    for (x,y,w,h) in [(544,388,87,92),(697,395,74,85),(544,253,75,72),
                       (681,253,90,72),(681,310,47,45)] {
        box(CGFloat(x), CGFloat(y), CGFloat(w), CGFloat(h), 10).fill()
    }
    color(0x64ffdc).setFill()
    box(165, 494, 694, 36, 18).fill()
}

func background() {
    NSGradient(starting: color(0xe4eeff), ending: color(0xf8fcff))!.draw(in: NSRect(x: 0,y: 0,width: 640,height: 380), angle: 90)
    for x in stride(from: 10, to: 640, by: 20) where x < 90 || x > 550 {
        color(0x416cea).withAlphaComponent(0.22 * abs(CGFloat(x-320)) / 320).setFill()
        for y in stride(from: 10, to: 380, by: 20) {
            box(CGFloat(x), CGFloat(y), 2, 2, 1).fill()
        }
    }
    func label(_ text: String, _ size: CGFloat, _ y: CGFloat, _ weight: NSFont.Weight, _ ink: Int) {
        let str = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                                .foregroundColor: color(ink)])
        str.draw(at: NSPoint(x: (640-str.size().width)/2, y: y))
    }
    label("QRSCAN", 32, 292, .bold, 0x162b61)
    label("Drag QRSCAN to Applications", 18, 257, .medium, 0x314878)
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 284,y: 170))
    arrow.line(to: NSPoint(x: 356,y: 170))
    arrow.move(to: NSPoint(x: 338,y: 188))
    arrow.line(to: NSPoint(x: 356,y: 170))
    arrow.line(to: NSPoint(x: 338,y: 152))
    arrow.lineWidth = 5
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    color(0x375bed).setStroke()
    arrow.stroke()
    label("Open QRSCAN from Applications and look in the menu bar.", 14, 51, .regular, 0x465984)
}

for factor in [1,2] {
    let suffix = factor == 1 ? "" : "@2x"
    for size in [16,32,128,256,512] {
        let pixels = size * factor
        try render("build/QRSCAN.iconset/icon_\(size)x\(size)\(suffix).png", pixels, pixels,
                   CGFloat(pixels)/1024, draw: icon)
    }
    try render("packaging/background\(suffix).png", 640*factor, 380*factor, CGFloat(factor), draw: background)
}
