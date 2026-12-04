import AppKit

enum ActionExecutor {
    static func run(_ item: MenuItem) {
        switch item.action {
        case .openURL:
            guard let url = URL(string: item.target) else { return }
            NSWorkspace.shared.open(url)
        case .launchApplication:
            let url = URL(fileURLWithPath: item.target)
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }
}
