import Carbon
import AppKit

struct Shortcut: Codable, Equatable {
    var key: String = "Q"
    var control = true
    var option = false
    var shift = true
    var command = false

    // Physical ANSI keys, labeled explicitly in Settings for non-US layouts.
    static let keys: [String: UInt32] = [
        "A": 0, "S": 1, "D": 2, "F": 3, "H": 4, "G": 5,
        "Z": 6, "X": 7, "C": 8, "V": 9, "B": 11, "Q": 12,
        "W": 13, "E": 14, "R": 15, "Y": 16, "T": 17,
        "O": 31, "U": 32, "I": 34, "P": 35, "L": 37,
        "J": 38, "K": 40, "N": 45, "M": 46
    ]
    static func recorded(keyCode: UInt16, flags: NSEvent.ModifierFlags) -> Shortcut? {
        guard !flags.contains(.function),
              let letter = keys.first(where: { $0.value == UInt32(keyCode) })?.key else { return nil }
        let candidate = Shortcut(key: letter, control: flags.contains(.control), option: flags.contains(.option),
                                 shift: flags.contains(.shift), command: flags.contains(.command))
        return candidate.isValid ? candidate : nil
    }

    var spokenLabel: String {
        [control ? "Control" : nil, option ? "Option" : nil, shift ? "Shift" : nil,
         command ? "Command" : nil, key].compactMap { $0 }.joined(separator: " ")
    }

    var isValid: Bool { Self.keys[key] != nil && (control || command) }
    var modifiers: UInt32 {
        UInt32((control ? controlKey : 0) | (option ? optionKey : 0)
            | (shift ? shiftKey : 0) | (command ? cmdKey : 0))
    }
    var label: String {
        (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "")
            + (command ? "⌘" : "") + key
    }
}

/// Carbon dispatches registered hot-key events on the application's main event loop.
/// No event tap, keyboard monitoring, or Accessibility permission is required.
final class ShortcutService {
    private var handler: EventHandlerRef?
    private var hotKey: EventHotKeyRef?
    private var current: Shortcut?
    private var held = false
    private var registrationID: UInt32 = 0

    func resetKeyState() { held = false }

    func keyChanged(pressed: Bool) {
        guard held != pressed else { return }
        held = pressed
        if pressed { onPress?() }
    }

    var onPress: (() -> Void)?

    init() {
        var events = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            guard result == noErr, identifier.signature == 0x51525343 else {
                return OSStatus(eventNotHandledErr)
            }
            let service = Unmanaged<ShortcutService>.fromOpaque(context).takeUnretainedValue()
            guard identifier.id == service.registrationID else { return OSStatus(eventNotHandledErr) }
            service.keyChanged(pressed: GetEventKind(event) == UInt32(kEventHotKeyPressed))
            return noErr
        }, 2, &events, Unmanaged.passUnretained(self).toOpaque(), &handler)
        if status != noErr { handler = nil }
    }

    func register(_ shortcut: Shortcut) throws {
        guard shortcut.isValid else { throw Failure(message: "Choose a letter and include Control or Command.") }
        guard handler != nil else { throw Failure(message: "The shortcut event handler could not start. Relaunch QRSCAN.") }
        if shortcut == current { return }
        var candidate: EventHotKeyRef?
        let status = RegisterEventHotKey(Shortcut.keys[shortcut.key]!, shortcut.modifiers,
            EventHotKeyID(signature: 0x51525343, id: registrationID &+ 1), GetApplicationEventTarget(), 0, &candidate)
        guard status == noErr, let candidate else {
            let previous = current.map { " \($0.label) is still active." } ?? " No shortcut is active."
            throw Failure(message: "Couldn’t register \(shortcut.label). Choose another combination." + previous)
        }
        // Register first so a conflict never removes the working shortcut.
        if let hotKey { UnregisterEventHotKey(hotKey) }
        registrationID &+= 1
        resetKeyState()
        hotKey = candidate
        current = shortcut
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }

    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }
}
