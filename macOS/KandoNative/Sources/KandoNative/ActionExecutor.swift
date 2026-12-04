import AppKit
import Foundation

@MainActor
enum ActionExecutor {
    static func run(_ workflow: KandoWorkflow?, store: MenuStore) {
        guard let actions = workflow?.actions else { return }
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
                case "open-settings":
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                case "delay":
                    // Delays are deliberately non-blocking in the UI process.
                    continue
                case "close-menu", "close-submenu":
                    continue
                default:
                    store.statusMessage = "This action is not implemented yet: \(action.type)"
                }
            } catch {
                store.statusMessage = "Action failed: \(error.localizedDescription)"
            }
        }
    }
}
