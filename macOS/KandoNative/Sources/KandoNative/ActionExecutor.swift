import AppKit
import CoreGraphics
import Foundation
import Network

@MainActor
enum ActionExecutor {
    /// Executes a workflow in order, keeping delays and network operations off the UI path.
    /// Returns false when the workflow switches to another configured menu.
    @discardableResult
    static func run(_ workflow: KandoWorkflow?, store: MenuStore) -> Bool {
        guard let actions = workflow?.actions else { return true }
        let shouldCloseMenu = !actions.contains(where: { $0.type == "open-menu" })

        Task { @MainActor in
            for action in actions {
                do {
                    try await execute(action, store: store)
                } catch {
                    store.statusMessage = "Action failed: \(error.localizedDescription)"
                }
            }
        }
        return shouldCloseMenu
    }

    private static func execute(_ action: KandoAction, store: MenuStore) async throws {
        switch action.type {
        case "open-uri":
            guard let raw = action.uri, let url = URL(string: resolvePlaceholders(raw)) else { return }
            NSWorkspace.shared.open(url)

        case "open-file":
            guard let path = action.path, !path.isEmpty else { return }
            NSWorkspace.shared.open(URL(fileURLWithPath: path))

        case "execute-command":
            guard let command = action.command, !command.isEmpty else { return }
            let resolvedCommand = resolvePlaceholders(command)
            let detached = action.detached ?? true
            let isolated = action.isolated ?? false
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                DispatchQueue.global(qos: .userInitiated).async {
                    let process = Process()
                    process.executableURL = URL(fileURLWithPath: "/bin/zsh")
                    process.arguments = ["-lc", resolvedCommand]
                    process.standardOutput = FileHandle.nullDevice
                    process.standardError = FileHandle.nullDevice
                    if isolated {
                        process.environment = [
                            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
                            "HOME": NSHomeDirectory(),
                            "LANG": Locale.current.identifier
                        ]
                    }
                    do {
                        try process.run()
                        if !detached {
                            process.waitUntilExit()
                            guard process.terminationStatus == 0 else {
                                throw NSError(
                                    domain: "KandoNative.Command",
                                    code: Int(process.terminationStatus),
                                    userInfo: [NSLocalizedDescriptionKey: "Command exited with status \\(process.terminationStatus)."]
                                )
                            }
                        }
                        continuation.resume()
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }

        case "set-clipboard":
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(action.text ?? "", forType: .string)

        case "open-menu":
            guard let name = action.menu,
                  let index = store.document.menus.firstIndex(where: { $0.root.name == name }) else {
                store.statusMessage = "The requested menu could not be found."
                return
            }
            store.selectedMenuIndex = index

        case "open-settings":
            NSApp.activate(ignoringOtherApps: true)
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)

        case "focus-window":
            let query = (action.appName ?? "").lowercased()
            if !query.isEmpty, let app = NSWorkspace.shared.runningApplications.first(where: {
                ($0.localizedName ?? "").lowercased().contains(query)
            }) {
                app.activate(options: [.activateIgnoringOtherApps])
            }

        case "simulate-hotkey":
            postHotkey(action.hotkey ?? "")

        case "execute-macro":
            for event in action.macro ?? [] {
                if let delay = event.delay, delay > 0 {
                    // Kando macro-event delays are expressed in milliseconds.
                    try? await Task.sleep(nanoseconds: UInt64(min(delay, 30_000) * 1_000_000))
                }
                postMacroEvent(event)
            }

        case "delay":
            let duration = max(0, min(action.duration ?? 0, 30))
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))

        case "send-websocket-message":
            guard let rawURL = action.url, let url = URL(string: rawURL) else { return }
            let socket = URLSession.shared.webSocketTask(with: url)
            socket.resume()
            try await socket.send(.string(action.message ?? ""))
            socket.cancel(with: .normalClosure, reason: nil)

        case "send-tcp-message":
            guard let host = action.host,
                  let portValue = action.port,
                  (1...65_535).contains(portValue),
                  let port = NWEndpoint.Port(rawValue: UInt16(portValue)) else { return }
            var payload = action.message ?? ""
            if action.appendNewline == true { payload += "\r\n" }
            let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: .tcp)
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: Data(payload.utf8), completion: .contentProcessed { _ in connection.cancel() })
                case .failed(let error):
                    Task { @MainActor in store.statusMessage = "TCP action failed: \(error.localizedDescription)" }
                    connection.cancel()
                case .cancelled:
                    break
                default:
                    break
                }
            }
            connection.start(queue: DispatchQueue.global(qos: .utility))

        case "close-menu", "close-submenu", "inhibit-shortcuts":
            return

        default:
            store.statusMessage = "This action is not implemented yet: \(action.type)"
        }
    }

    private static func resolvePlaceholders(_ value: String) -> String {
        let appName = NSWorkspace.shared.frontmostApplication?.localizedName ?? ""
        let pointer = NSEvent.mouseLocation
        return value
            .replacingOccurrences(of: "{{app_name}}", with: appName)
            .replacingOccurrences(of: "{{window_name}}", with: "")
            .replacingOccurrences(of: "{{pointer_x}}", with: String(Int(pointer.x)))
            .replacingOccurrences(of: "{{pointer_y}}", with: String(Int(pointer.y)))
    }

    private static func postHotkey(_ shortcut: String) {
        let parts = shortcut.split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        guard let key = parts.last, !parts.isEmpty, let code = keyCode(for: String(key)) else { return }
        var flags: CGEventFlags = []
        for modifier in parts.dropLast() {
            switch modifier {
            case "command", "cmd", "super": flags.insert(.maskCommand)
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
        CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: event.type == "keyDown")?.post(tap: .cghidEventTap)
    }

    private static func keyCode(for key: String) -> CGKeyCode? {
        let keys: [String: CGKeyCode] = [
            "space": 49, "return": 36, "enter": 36, "tab": 48, "escape": 53, "delete": 51, "backspace": 51,
            "control": 59, "shift": 56, "alt": 58, "option": 58, "command": 55, "meta": 55,
            "left": 123, "right": 124, "down": 125, "up": 126,
            "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
            "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
            "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26,
            "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38,
            "k": 40, "n": 45, "m": 46
        ]
        return keys[key.lowercased()]
    }
}
