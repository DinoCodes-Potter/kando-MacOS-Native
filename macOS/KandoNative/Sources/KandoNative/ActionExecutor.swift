import AppKit
import CoreGraphics
import Foundation

@MainActor
enum ActionExecutor {
    /// Executes a native subset of Kando workflow actions.
    /// Returns false when a workflow switches menus and the panel should remain open.
    @discardableResult
    static func run(_ workflow: KandoWorkflow?, store: MenuStore) -> Bool {
        guard let actions = workflow?.actions else { return true }
        var shouldCloseMenu = true

        for action in actions {
            do {
                switch action.type {
                case "open-uri":
                    guard let raw = action.uri, let url = URL(string: raw) else { continue }
                    NSWorkspace.shared.open(url)
                case "open-file":
                    guard let path = action.path, !path.isEmpty else { continue }
                    NSWorkspace.shared.open(URL(fileURLWithPath: path))
                case "execute-command":
                    guard let command = action.command, !command.isEmpty else { continue }
                    let process = Process()
                    process.executableURL = URL(fileURLWithPath: "/bin/zsh")
                    process.arguments = ["-lc", command]
                    process.standardOutput = FileHandle.nullDevice
                    process.standardError = FileHandle.nullDevice
                    try process.run()
                case "set-clipboard":
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(action.text ?? "", forType: .string)
                case "open-menu":
                    guard let name = action.menu,
                          let index = store.document.menus.firstIndex(where: { $0.root.name == name }) else {
                        store.statusMessage = "The requested menu could not be found."
                        continue
                    }
                    store.selectedMenuIndex = index
                    shouldCloseMenu = false
                case "open-settings":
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
                    for event in action.macro ?? [] { postMacroEvent(event) }
                case "delay":
                    // Delays are deliberately non-blocking; serialized delay workflows are still pending.
                    continue
                case "close-menu", "close-submenu", "inhibit-shortcuts":
                    continue
                default:
                    store.statusMessage = "This action is not implemented yet: \(action.type)"
                }
            } catch {
                store.statusMessage = "Action failed: \(error.localizedDescription)"
            }
        }
        return shouldCloseMenu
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
            "space": 49, "return": 36, "enter": 36, "tab": 48, "escape": 53, "delete": 51,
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
