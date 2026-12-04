import AppKit
import SwiftUI

@main
@MainActor
struct KandoNativeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings { NativeSettingsView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var menuPanel: RadialMenuPanel!
    private let hotKey = GlobalHotKey()
    private var shortcutMenuIndices: [[Int]] = []
    private let distributedCommandName = Notification.Name("menu.kando.native.command")

    func applicationDidFinishLaunching(_ notification: Notification) {
        if activateExistingInstanceIfNeeded() {
            return
        }

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleDistributedCommand(_:)),
            name: distributedCommandName,
            object: nil,
            suspensionBehavior: .deliverImmediately
        )
        NSApp.setActivationPolicy(.accessory)
        menuPanel = RadialMenuPanel()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "circle.grid.3x3.fill", accessibilityDescription: "Kando")
            button.toolTip = "Kando Native"
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        let store = MenuStore.shared
        hotKey.handler = { [weak self] slot in self?.handleShortcut(slot: slot) }
        store.onShortcutChange = { [weak self] in self?.registerConfiguredShortcuts() }
        registerConfiguredShortcuts()
    }

    /// Build one Carbon registration per unique shortcut. Menus sharing a shortcut are
    /// grouped so a repeated press can cycle between them without registering duplicates.
    private func activateExistingInstanceIfNeeded() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier else { return false }
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let existing = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .first { $0.processIdentifier != currentPID }
        guard let existing else { return false }

        let requestedURL = CommandLine.arguments.dropFirst().compactMap(URL.init(string:)).first
        DistributedNotificationCenter.default().postNotificationName(
            distributedCommandName,
            object: nil,
            userInfo: [
                "action": requestedURL == nil ? "toggle" : "open-url",
                "url": requestedURL?.absoluteString ?? ""
            ],
            options: [.deliverImmediately]
        )
        existing.activate(options: [.activateIgnoringOtherApps])
        NSApp.terminate(nil)
        return true
    }

    @objc private func handleDistributedCommand(_ notification: Notification) {
        guard let info = notification.userInfo,
              let action = info["action"] as? String else { return }
        if action == "open-url", let rawURL = info["url"] as? String, let url = URL(string: rawURL) {
            route(url)
        } else {
            toggleMenu()
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach(route)
    }

    private func route(_ url: URL) {
        guard url.scheme?.lowercased() == "kando-native" else { return }
        let host = url.host?.lowercased() ?? ""
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let query = Dictionary(
            uniqueKeysWithValues: (components?.queryItems ?? []).compactMap { item in
                item.value.map { (item.name, $0) }
            }
        )

        switch host {
        case "settings":
            openSettings()
        case "toggle":
            toggleMenu()
        case "show-menu", "menu":
            let requestedName = query["name"] ?? url.pathComponents.dropFirst().first
            if let requestedName,
               let index = MenuStore.shared.document.menus.firstIndex(where: { $0.root.name == requestedName }) {
                MenuStore.shared.selectedMenuIndex = index
            }
            menuPanel.show()
        case "show", "open":
            if let requestedName = query["name"],
               let index = MenuStore.shared.document.menus.firstIndex(where: { $0.root.name == requestedName }) {
                MenuStore.shared.selectedMenuIndex = index
            }
            menuPanel.show()
        default:
            return
        }
    }

    private func registerConfiguredShortcuts() {
        let store = MenuStore.shared
        var groups: [String: [Int]] = [:]

        if !store.shortcutsInhibited {
            for (index, menu) in store.document.menus.enumerated() {
                let shortcut = menu.shortcut.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !shortcut.isEmpty else { continue }
                groups[shortcut, default: []].append(index)
            }
        }

        let toggleShortcut = NativeGeneralSettingsStore.shared.settings.toggleShortcutsShortcut
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !toggleShortcut.isEmpty {
            // A negative index is reserved for the global enable/disable shortcut.
            groups[toggleShortcut, default: []].insert(-1, at: 0)
        }

        let keys = groups.keys.sorted()
        shortcutMenuIndices = keys.map { groups[$0] ?? [] }
        hotKey.register(shortcuts: keys)
    }

    private func handleShortcut(slot: Int) {
        guard shortcutMenuIndices.indices.contains(slot) else { return }
        let indices = shortcutMenuIndices[slot]
        let store = MenuStore.shared

        // The all-shortcuts switch takes priority over a menu sharing the same binding.
        if indices.contains(-1) {
            store.toggleManualShortcutInhibition()
            return
        }

        guard !indices.isEmpty else { return }
        let context = MacOSAccessibility.currentContext()
        let choices = store.matchingMenuIndexes(in: indices.filter { $0 >= 0 }, context: context)
        guard let firstMatch = choices.first else { return }

        let behaviour = NativeGeneralSettingsStore.shared.settings.sameShortcutBehavior
        if menuPanel.isVisible, choices.contains(store.selectedMenuIndex) {
            switch behaviour {
            case "nothing":
                return
            case "close":
                menuPanel.close()
                return
            case "re-open":
                // Re-show the same menu at the current pointer/display location.
                menuPanel.close()
                menuPanel.show()
                return
            case "cycle-from-first", "cycle-from-recent":
                guard choices.count > 1,
                      let currentPosition = choices.firstIndex(of: store.selectedMenuIndex) else {
                    return
                }
                store.selectedMenuIndex = choices[(currentPosition + 1) % choices.count]
                return
            default:
                return
            }
        }

        if behaviour == "cycle-from-recent",
           !menuPanel.isVisible,
           let recent = choices.firstIndex(of: store.selectedMenuIndex),
           choices.count > 1 {
            store.selectedMenuIndex = choices[(recent + 1) % choices.count]
        } else {
            store.selectedMenuIndex = firstMatch
        }
        if !menuPanel.isVisible { menuPanel.show() }
    }

    @objc private func statusItemClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showStatusMenu()
        } else {
            toggleMenu()
        }
    }

    private func showStatusMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open Radial Menu", action: #selector(toggleMenu), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))
        let shortcutTitle = MenuStore.shared.shortcutsManuallyDisabled
            ? "Enable All Shortcuts"
            : "Disable All Shortcuts"
        menu.addItem(NSMenuItem(title: shortcutTitle, action: #selector(toggleShortcuts), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Kando Native", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items { item.target = self }
        guard let button = statusItem.button else { return }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height), in: button)
    }

    @objc private func toggleMenu() {
        if menuPanel.isVisible {
            menuPanel.close()
        } else if MenuStore.shared.currentMenu != nil {
            menuPanel.show()
        }
    }

    @objc private func toggleShortcuts() {
        MenuStore.shared.toggleManualShortcutInhibition()
    }

    @objc private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }

    @objc private func quit() { NSApp.terminate(nil) }

    func applicationWillTerminate(_ notification: Notification) {
        hotKey.unregister()
        DistributedNotificationCenter.default().removeObserver(self, name: distributedCommandName, object: nil)
    }
}
