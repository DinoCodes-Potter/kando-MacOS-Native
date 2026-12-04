import Carbon
import Foundation

/// Registers all configured menu shortcuts with Carbon. One registration is kept per
/// unique chord; AppDelegate uses the returned slot to cycle menus sharing that chord.
final class GlobalHotKey {
    var handler: (@MainActor (Int) -> Void)?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var eventHandlerRef: EventHandlerRef?

    func register(shortcuts: [String]) {
        unregister()
        guard !shortcuts.isEmpty else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return noErr }
            var receivedID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                UInt32(MemoryLayout<EventHotKeyID>.size),
                nil,
                &receivedID
            )
            guard status == noErr, receivedID.signature == OSType(0x4B414E44), receivedID.id > 0 else {
                return noErr
            }
            let manager = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
            let slot = Int(receivedID.id - 1)
            Task { @MainActor in manager.handler?(slot) }
            return noErr
        }

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            userData,
            &eventHandlerRef
        )
        guard status == noErr else { return }

        for (index, shortcut) in shortcuts.enumerated() {
            let parsed = Self.parse(shortcut)
            guard let keyCode = parsed.keyCode else { continue }
            let id = EventHotKeyID(signature: OSType(0x4B414E44), id: UInt32(index + 1))
            var ref: EventHotKeyRef?
            let result = RegisterEventHotKey(
                keyCode,
                parsed.modifiers,
                id,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if result == noErr, let ref { hotKeyRefs.append(ref) }
        }
    }

    func unregister() {
        for ref in hotKeyRefs { UnregisterEventHotKey(ref) }
        hotKeyRefs.removeAll()
        if let eventHandlerRef { RemoveEventHandler(eventHandlerRef) }
        eventHandlerRef = nil
    }

    private static func parse(_ shortcut: String) -> (keyCode: UInt32?, modifiers: UInt32) {
        let parts = shortcut.split(separator: "+").map {
            $0.trimmingCharacters(in: .whitespaces).lowercased()
        }
        guard let key = parts.last, !parts.isEmpty else { return (nil, 0) }

        var modifiers: UInt32 = 0
        for modifier in parts.dropLast() {
            switch modifier {
            case "control", "ctrl": modifiers |= UInt32(controlKey)
            case "command", "cmd", "super", "meta": modifiers |= UInt32(cmdKey)
            case "shift": modifiers |= UInt32(shiftKey)
            case "option", "alt": modifiers |= UInt32(optionKey)
            default: break
            }
        }

        let keys: [String: UInt32] = [
            "altleft": 58,
            "altright": 61,
            "arrowdown": 125,
            "arrowleft": 123,
            "arrowright": 124,
            "arrowup": 126,
            "audiovolumedown": 73,
            "audiovolumemute": 74,
            "audiovolumeup": 72,
            "backquote": 50,
            "backslash": 42,
            "backspace": 51,
            "bracketleft": 33,
            "bracketright": 30,
            "capslock": 57,
            "comma": 43,
            "contextmenu": 110,
            "controlleft": 59,
            "controlright": 62,
            "delete": 117,
            "digit0": 29,
            "digit1": 18,
            "digit2": 19,
            "digit3": 20,
            "digit4": 21,
            "digit5": 23,
            "digit6": 22,
            "digit7": 26,
            "digit8": 28,
            "digit9": 25,
            "end": 119,
            "enter": 36,
            "equal": 24,
            "escape": 53,
            "f1": 122,
            "f10": 109,
            "f11": 103,
            "f12": 111,
            "f13": 105,
            "f14": 107,
            "f15": 113,
            "f16": 106,
            "f17": 64,
            "f18": 79,
            "f19": 80,
            "f2": 120,
            "f20": 90,
            "f3": 99,
            "f4": 118,
            "f5": 96,
            "f6": 97,
            "f7": 98,
            "f8": 100,
            "f9": 101,
            "home": 115,
            "insert": 114,
            "intlbackslash": 10,
            "intlro": 94,
            "intlyen": 93,
            "keya": 0,
            "keyb": 11,
            "keyc": 8,
            "keyd": 2,
            "keye": 14,
            "keyf": 3,
            "keyg": 5,
            "keyh": 4,
            "keyi": 34,
            "keyj": 38,
            "keyk": 40,
            "keyl": 37,
            "keym": 46,
            "keyn": 45,
            "keyo": 31,
            "keyp": 35,
            "keyq": 12,
            "keyr": 15,
            "keys": 1,
            "keyt": 17,
            "keyu": 32,
            "keyv": 9,
            "keyw": 13,
            "keyx": 7,
            "keyy": 16,
            "keyz": 6,
            "lang1": 104,
            "lang2": 102,
            "metaleft": 55,
            "metaright": 54,
            "minus": 27,
            "numlock": 71,
            "numpad0": 82,
            "numpad1": 83,
            "numpad2": 84,
            "numpad3": 85,
            "numpad4": 86,
            "numpad5": 87,
            "numpad6": 88,
            "numpad7": 89,
            "numpad8": 91,
            "numpad9": 92,
            "numpadadd": 69,
            "numpadcomma": 95,
            "numpaddecimal": 65,
            "numpaddivide": 75,
            "numpadenter": 76,
            "numpadequal": 81,
            "numpadmultiply": 67,
            "numpadsubtract": 78,
            "pagedown": 121,
            "pageup": 116,
            "period": 47,
            "quote": 39,
            "semicolon": 41,
            "shiftleft": 56,
            "shiftright": 60,
            "slash": 44,
            "space": 49,
            "tab": 48,
            "wakeup": 48,
            "control": 59, "ctrl": 59, "command": 55, "cmd": 55, "meta": 55, "super": 55,
            "shift": 56, "alt": 58, "option": 58, "spacebar": 49
        ]
        return (keys[key], modifiers)
    }

    deinit { unregister() }
}
