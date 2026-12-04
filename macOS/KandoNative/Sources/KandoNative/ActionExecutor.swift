import AppKit
import CoreGraphics
import Foundation
import Network

@MainActor
enum ActionExecutor {
    /// Execute a Kando workflow in order. Shortcut inhibition is held for the entire
    /// workflow and always released, even when an action fails.
    static func run(
        _ workflow: KandoWorkflow?,
        store: MenuStore,
        onClose: @escaping () -> Void,
        onCloseSubmenu: @escaping () -> Void
    ) {
        guard let actions = workflow?.actions, !actions.isEmpty else { return }

        Task { @MainActor in
            // Read Accessibility state and pointer coordinates once per workflow, not once per action.
            let context = MacOSAccessibility.currentContext()
            let shouldInhibitShortcuts = actions.contains { $0.type == "inhibit-shortcuts" }
            if shouldInhibitShortcuts { store.beginShortcutInhibition() }
            defer {
                if shouldInhibitShortcuts { store.endShortcutInhibition() }
            }

            do {
                for action in actions {
                    switch action.type {
                    case "close-menu":
                        onClose()
                    case "close-submenu":
                        onCloseSubmenu()
                    case "open-menu":
                        guard let name = action.menu, !name.isEmpty,
                              let index = store.document.menus.firstIndex(where: { $0.root.name == name }) else {
                            throw ActionError.menuNotFound(action.menu ?? "")
                        }
                        store.selectedMenuIndex = index
                    case "inhibit-shortcuts":
                        // The inhibition is acquired once above and released in defer.
                        break
                    default:
                        try await execute(action, context: context)
                    }
                }
            } catch {
                // Match upstream: stop at the first failed action, report it, and release
                // shortcut inhibition through the defer above.
                store.statusMessage = "Action failed: \(error.localizedDescription)"
            }
        }
    }

    private static func execute(
        _ action: KandoAction,
        context: NativeWindowContext
    ) async throws {
        switch action.type {
        case "open-uri":
            guard let raw = action.uri else { return }
            let resolved = resolvePlaceholders(raw, context: context)
            guard let url = URL(string: resolved) else { throw ActionError.invalidURL(resolved) }
            NSWorkspace.shared.open(url)

        case "open-file":
            guard let rawPath = action.path, !rawPath.isEmpty else { return }
            NSWorkspace.shared.open(URL(fileURLWithPath: resolvePlaceholders(rawPath, context: context)))

        case "execute-command":
            guard let command = action.command, !command.isEmpty else { return }
            let resolvedCommand = resolvePlaceholders(command, context: context)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = ["-lc", resolvedCommand]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            if action.isolated == true {
                process.environment = [
                    "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
                    "HOME": NSHomeDirectory(),
                    "LANG": Locale.current.identifier
                ]
            }

            if action.detached ?? true {
                try process.run()
            } else {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    DispatchQueue.global(qos: .userInitiated).async {
                        do {
                            try process.run()
                            process.waitUntilExit()
                            guard process.terminationStatus == 0 else {
                                throw ActionError.commandFailed(Int(process.terminationStatus))
                            }
                            continuation.resume()
                        } catch {
                            continuation.resume(throwing: error)
                        }
                    }
                }
            }

        case "set-clipboard":
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(resolvePlaceholders(action.text ?? "", context: context), forType: .string)

        case "open-settings":
            NSApp.activate(ignoringOtherApps: true)
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)

        case "focus-window":
            let appName = action.appName ?? context.appName
            let focused = MacOSAccessibility.focusWindow(
                appName: appName,
                windowName: action.windowName
            )
            if !focused {
                throw ActionError.windowNotFound(app: appName, window: action.windowName ?? "")
            }

        case "simulate-hotkey":
            postHotkey(action.hotkey ?? "")

        case "execute-macro":
            for event in action.macro ?? [] {
                if let delay = event.delay, delay > 0 {
                    // Upstream macro delays are milliseconds, not seconds.
                    let boundedDelay = min(max(delay, 0), 60_000)
                    try await Task.sleep(nanoseconds: UInt64(boundedDelay * 1_000_000))
                }
                postMacroEvent(event)
            }

        case "delay":
            let duration = min(max(action.duration ?? 0, 0), 60)
            if duration > 0 {
                try await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            }

        case "send-websocket-message":
            guard let rawURL = action.url, let url = URL(string: resolvePlaceholders(rawURL, context: context)) else {
                throw ActionError.invalidURL(action.url ?? "")
            }
            let socket = URLSession.shared.webSocketTask(with: url)
            socket.resume()
            defer { socket.cancel(with: .normalClosure, reason: nil) }
            try await socket.send(.string(resolvePlaceholders(action.message ?? "", context: context)))

        case "send-tcp-message":
            guard let rawHost = action.host, !rawHost.isEmpty, let portValue = action.port,
                  (1...65_535).contains(portValue),
                  let port = NWEndpoint.Port(rawValue: UInt16(portValue)) else {
                throw ActionError.invalidTCPDestination
            }
            let host = resolvePlaceholders(rawHost, context: context)
            var payload = resolvePlaceholders(action.message ?? "", context: context)
            if action.appendNewline == true { payload += "\r\n" }
            try await sendTCP(host: host, port: port, payload: payload)

        case "close-menu", "close-submenu", "open-menu", "inhibit-shortcuts":
            // Handled by the workflow coordinator above.
            break

        default:
            throw ActionError.unsupportedAction(action.type)
        }
    }

    private static func sendTCP(host: String, port: NWEndpoint.Port, payload: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let queue = DispatchQueue(label: "menu.kando.native.tcp")
            let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: .tcp)
            var completed = false

            func finish(_ result: Result<Void, Error>) {
                guard !completed else { return }
                completed = true
                connection.cancel()
                switch result {
                case .success: continuation.resume()
                case .failure(let error): continuation.resume(throwing: error)
                }
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: Data(payload.utf8), completion: .contentProcessed { error in
                        if let error { finish(.failure(error)) } else { finish(.success(())) }
                    })
                case .failed(let error):
                    finish(.failure(error))
                case .cancelled:
                    break
                default:
                    break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + 10) {
                finish(.failure(ActionError.networkTimeout))
            }
        }
    }

    private static func resolvePlaceholders(_ value: String, context: NativeWindowContext) -> String {
        return value
            .replacingOccurrences(of: "{{app_name}}", with: context.appName)
            .replacingOccurrences(of: "{{window_name}}", with: context.windowName)
            .replacingOccurrences(of: "{{pointer_x}}", with: String(Int(context.pointerX)))
            .replacingOccurrences(of: "{{pointer_y}}", with: String(Int(context.pointerY)))
    }

    private static func postHotkey(_ shortcut: String) {
        let parts = shortcut.split(separator: "+").map {
            $0.trimmingCharacters(in: .whitespaces).lowercased()
        }
        guard let key = parts.last, let code = keyCode(for: String(key)) else { return }

        var flags: CGEventFlags = []
        for modifier in parts.dropLast() {
            switch modifier {
            case "command", "cmd", "super", "meta": flags.insert(.maskCommand)
            case "control", "ctrl": flags.insert(.maskControl)
            case "shift": flags.insert(.maskShift)
            case "option", "alt": flags.insert(.maskAlternate)
            default: break
            }
        }
        let down = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true)
        down?.flags = flags
        down?.post(tap: .cghidEventTap)
        let up = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false)
        up?.flags = flags
        up?.post(tap: .cghidEventTap)
    }

    private static func postMacroEvent(_ event: KandoMacroEvent) {
        guard let code = keyCode(for: event.key) else { return }
        let isDown = event.type == "keyDown"
        CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: isDown)?.post(tap: .cghidEventTap)
    }

    private static func keyCode(for key: String) -> CGKeyCode? {
        let keys: [String: CGKeyCode] = [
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
            "ctrl": 59, "control": 59, "shift": 56, "option": 58, "alt": 58,
            "command": 55, "cmd": 55, "meta": 55, "left": 123, "right": 124,
            "up": 126, "down": 125, "return": 36, "esc": 53
        ]
        return keys[key.lowercased()]
    }
}

private enum ActionError: LocalizedError {
    case invalidURL(String)
    case invalidTCPDestination
    case networkTimeout
    case commandFailed(Int)
    case menuNotFound(String)
    case windowNotFound(app: String, window: String)
    case unsupportedAction(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL(let value): return "Invalid URL: \(value)"
        case .invalidTCPDestination: return "The TCP destination is invalid."
        case .networkTimeout: return "The network action timed out."
        case .commandFailed(let status): return "The command exited with status \(status)."
        case .menuNotFound(let name): return "No configured menu is named “\(name)”."
        case .windowNotFound(let app, let window):
            return "No matching window was found (application: \(app), window: \(window)). Check macOS Accessibility permissions."
        case .unsupportedAction(let type): return "This Kando action is not implemented: \(type)"
        }
    }
}
