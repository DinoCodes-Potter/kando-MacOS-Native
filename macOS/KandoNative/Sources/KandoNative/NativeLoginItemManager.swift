import Combine
import Foundation
import ServiceManagement

@MainActor
final class NativeLoginItemManager: ObservableObject {
    static let shared = NativeLoginItemManager()

    @Published private(set) var isEnabled = false
    @Published private(set) var requiresApproval = false
    @Published private(set) var statusMessage = ""

    private init() { refresh() }

    func refresh() {
        switch SMAppService.mainApp.status {
        case .enabled:
            isEnabled = true
            requiresApproval = false
            statusMessage = "Kando Native will launch when you log in."
        case .requiresApproval:
            isEnabled = false
            requiresApproval = true
            statusMessage = "Approve Kando Native in System Settings → General → Login Items."
        case .notRegistered:
            isEnabled = false
            requiresApproval = false
            statusMessage = "Launch at login is disabled."
        case .notFound:
            isEnabled = false
            requiresApproval = false
            statusMessage = "Login item registration requires a properly packaged .app."
        @unknown default:
            isEnabled = false
            requiresApproval = false
            statusMessage = "macOS returned an unknown login-item status."
        }
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            statusMessage = "Could not update login item: \(error.localizedDescription)"
            refresh()
        }
    }
}
