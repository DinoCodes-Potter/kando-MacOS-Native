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

    func applicationDidFinishLaunching(_ notification: Notification) {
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
        if NSEvent.current?.type == .rightMouseUp {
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
    }
}
