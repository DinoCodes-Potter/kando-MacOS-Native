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
            "space": 49, "return": 36, "enter": 36, "tab": 48, "escape": 53, "esc": 53,
            "delete": 51, "backspace": 51, "capslock": 57, "shift": 56, "leftshift": 56, "rightshift": 60,
            "control": 59, "ctrl": 59, "leftcontrol": 59, "rightcontrol": 62,
            "option": 58, "alt": 58, "leftalt": 58, "rightalt": 61,
            "command": 55, "cmd": 55, "meta": 55, "leftmeta": 55, "rightmeta": 54,
            "fn": 63, "left": 123, "right": 124, "down": 125, "up": 126,
            "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
            "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
            "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29,
            "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
            "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98,
            "f8": 100, "f9": 101, "f10": 109, "f11": 103, "f12": 111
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
