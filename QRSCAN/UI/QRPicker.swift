import AppKit

@MainActor
final class QRPicker {
    private let batch: ScanBatch
    private let choices: [QRChoice]
    private let choose: (QRChoice) -> Void
    private let cancel: () -> Void
    private(set) var windows: [PickerWindow] = []
    private(set) var focused = 0
    private var buttons: [Int: CodeButton] = [:]
    private var captions: [NSTextField] = []

    init(batch: ScanBatch, choose: @escaping (QRChoice) -> Void, cancel: @escaping () -> Void) {
        self.batch = batch
        choices = QRChoice.ordered(in: batch)
        self.choose = choose
        self.cancel = cancel
    }

    func show() -> Bool {
        guard prepare(screens: NSScreen.screens) else { return false }
        NSApp.activate(ignoringOtherApps: true)
        windows.forEach { $0.orderFrontRegardless() }
        windows.first?.makeKey()
        return true
    }

    func prepare(screens: [NSScreen]) -> Bool {
        guard choices.count > 1, windows.isEmpty, screens.count == batch.frames.count else { return false }
        for frame in batch.frames {
            guard let screen = screens.first(where: {
                ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == frame.displayID
            }), screen.frame.size == frame.displayBounds.size else {
                close()
                return false
            }
            let window = PickerWindow(contentRect: screen.frame, styleMask: .borderless,
                                      backing: .buffered, defer: false)
            window.setFrame(screen.frame, display: false)
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.isReleasedWhenClosed = false
            window.hasShadow = false
            window.acceptsMouseMovedEvents = true
            window.picker = self
            windows.append(window)
            let canvas = NSView(frame: CGRect(origin: .zero, size: screen.frame.size))
            window.contentView = canvas
            canvas.wantsLayer = true
            canvas.layer?.contents = frame.image
            canvas.layer?.contentsGravity = .resize
            let shade = NSView(frame: canvas.bounds)
            shade.wantsLayer = true
            shade.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.42).cgColor
            canvas.addSubview(shade)
            for (number, choice) in choices.enumerated() where choice.frameID == frame.id {
                let button = CodeButton(frame: choice.rect(in: canvas.bounds))
                button.title = String(number + 1)
                button.isBordered = false
                button.setAccessibilityLabel("QR code \(number + 1) of \(choices.count), \(choice.preview)")
                button.tag = number
                button.target = self
                button.action = #selector(selectButton(_:))
                button.onHover = { [weak self] in self?.focus(number) }
                canvas.addSubview(button)
                buttons[number] = button
            }
            let caption = NSTextField(labelWithString: "")
            caption.font = .systemFont(ofSize: 15, weight: .semibold)
            caption.alignment = .center
            caption.textColor = .white
            caption.backgroundColor = NSColor(white: 0.1, alpha: 0.96)
            caption.drawsBackground = true
            caption.lineBreakMode = .byTruncatingTail
            caption.maximumNumberOfLines = 1
            caption.wantsLayer = true
            caption.layer?.cornerRadius = 9
            caption.layer?.masksToBounds = true
            canvas.addSubview(caption)
            captions.append(caption)
        }
        focus(0)
        return true
    }

    private func focus(_ index: Int) {
        let changed = focused != index
        focused = index
        for (number, button) in buttons {
            button.selectedCode = number == index
        }
        let choice = choices[index]
        if changed, let button = buttons[index] {
            NSAccessibility.post(element: button, notification: .focusedUIElementChanged)
        }
        for caption in captions {
            guard let canvas = caption.superview else { continue }
            caption.stringValue = "  \(index + 1) of \(choices.count)    ·    Tab to move    Return to select    Esc to cancel    ·    \(choice.preview)  "
            let width = min(canvas.bounds.width - 24, caption.intrinsicContentSize.width + 16)
            var rect = CGRect(x: (canvas.bounds.width - width) / 2, y: 32, width: width, height: 28)
            let obstacles = buttons.values.filter { $0.superview === canvas }.map(\.frame)
            // Keep the hint away from targets, including codes near the Dock.
            for y in stride(from: CGFloat(32), through: canvas.bounds.height - 44, by: 32) {
                rect.origin.y = y
                if !obstacles.contains(where: { $0.intersects(rect) }) { break }
            }
            caption.frame = rect
            caption.isHidden = obstacles.contains(where: { $0.intersects(rect) })
        }
    }

    @objc private func selectButton(_ sender: CodeButton) {
        guard buttons[sender.tag] === sender else { return }
        select(sender.tag)
    }

    private func select(_ index: Int) {
        guard !windows.isEmpty else { return }
        let choice = choices[index]
        close()
        choose(choice)
    }

    func handleKey(_ code: UInt16, backwards: Bool) -> Bool {
        guard !windows.isEmpty else { return false }
        switch code {
        case 48: focus((focused + (backwards ? choices.count - 1 : 1)) % choices.count)
        case 36, 76: select(focused)
        case 53: close(); cancel()
        default: return false
        }
        return true
    }

    func close() {
        for window in windows {
            window.orderOut(nil)
            window.picker = nil
            window.contentView = nil
            window.close()
        }
        windows.removeAll()
        buttons.removeAll()
        captions.removeAll()
    }
}

final class PickerWindow: NSWindow {
    weak var picker: QRPicker?
    override var canBecomeKey: Bool { true }
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, picker?.handleKey(event.keyCode,
            backwards: event.modifierFlags.contains(.shift)) == true { return }
        super.sendEvent(event)
    }
}

final class CodeButton: NSButton {
    var onHover: (() -> Void)?
    var selectedCode = false {
        didSet {
            needsDisplay = true
            setAccessibilityValue(selectedCode ? "Selected" : "Available")
        }
    }
    private var hoverArea: NSTrackingArea?
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }
    override func mouseEntered(with event: NSEvent) { onHover?() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    override func draw(_ dirtyRect: NSRect) {
        let color = selectedCode ? NSColor.systemYellow : NSColor.white
        let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 3), xRadius: 6, yRadius: 6)
        NSColor.black.setStroke()
        outline.lineWidth = 6
        outline.stroke()
        color.setStroke()
        outline.lineWidth = selectedCode ? 4 : 2
        outline.stroke()
        let label = NSAttributedString(string: title, attributes: [
            .font: NSFont.boldSystemFont(ofSize: 14), .foregroundColor: NSColor.black
        ])
        let badge = CGRect(x: 3, y: 3, width: max(24, label.size().width + 10), height: 24)
        color.setFill()
        NSBezierPath(roundedRect: badge, xRadius: 5, yRadius: 5).fill()
        label.draw(at: CGPoint(x: badge.midX - label.size().width / 2, y: badge.midY - label.size().height / 2))
    }
}
