import Carbon
import Foundation

/// Registers a system-wide shortcut through Carbon's hot-key API.
final class GlobalHotKey {
    var handler: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let signature = OSType(0x4B414E44)
    private let identifier: UInt32 = 1

    func register(shortcut: String = "Control+Space") {
        unregister()
        let parsed = Self.parse(shortcut)
        guard let keyCode = parsed.keyCode else { return }

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return noErr }
                var receivedID = EventHotKeyID()
                let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID), nil, UInt32(MemoryLayout<EventHotKeyID>.size), nil, &receivedID)
                guard status == noErr, receivedID.signature == OSType(0x4B414E44), receivedID.id == 1 else { return noErr }
                let manager = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { manager.handler?() }
                return noErr
            },
            1, &eventType, userData, &eventHandlerRef
        )
        guard handlerStatus == noErr else { return }

        let hotKeyID = EventHotKeyID(signature: signature, id: identifier)
        let registrationStatus = RegisterEventHotKey(keyCode, parsed.modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
        if registrationStatus != noErr { unregister() }
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let eventHandlerRef { RemoveEventHandler(eventHandlerRef) }
        hotKeyRef = nil
        eventHandlerRef = nil
    }

    private static func parse(_ shortcut: String) -> (keyCode: UInt32?, modifiers: UInt32) {
        let parts = shortcut.split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        guard let key = parts.last, !parts.isEmpty else { return (nil, 0) }
        var modifiers: UInt32 = 0
        for modifier in parts.dropLast() {
            switch modifier {
            case "control", "ctrl": modifiers |= UInt32(controlKey)
            case "command", "cmd", "super": modifiers |= UInt32(cmdKey)
            case "shift": modifiers |= UInt32(shiftKey)
            case "option", "alt": modifiers |= UInt32(optionKey)
            default: break
            }
        }
        let keys: [String: UInt32] = [
            "space": 49, "return": 36, "enter": 36, "tab": 48, "escape": 53, "esc": 53, "delete": 51,
            "left": 123, "right": 124, "down": 125, "up": 126,
            "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11,
            "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
            "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26,
            "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35,
            "l": 37, "j": 38, "k": 40, "n": 45, "m": 46
        ]
        return (keys[key], modifiers)
    }

    deinit { unregister() }
}
