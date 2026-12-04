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
        guard !store.shortcutsInhibited else {
            shortcutMenuIndices = []
            hotKey.unregister()
            return
        }

        var groups: [String: [Int]] = [:]
        for (index, menu) in store.document.menus.enumerated() {
            let shortcut = menu.shortcut.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !shortcut.isEmpty else { continue }
            groups[shortcut, default: []].append(index)
        }

        let keys = groups.keys.sorted()
        shortcutMenuIndices = keys.map { groups[$0] ?? [] }
        hotKey.register(shortcuts: keys)
    }

    private func handleShortcut(slot: Int) {
        guard shortcutMenuIndices.indices.contains(slot),
              let first = shortcutMenuIndices[slot].first else { return }

        let store = MenuStore.shared
        let context = MacOSAccessibility.currentContext()
        let choices = store.matchingMenuIndexes(in: shortcutMenuIndices[slot], context: context)
        guard let firstMatch = choices.first else { return }

        if menuPanel.isVisible, choices.contains(store.selectedMenuIndex) {
            guard choices.count > 1,
                  let currentPosition = choices.firstIndex(of: store.selectedMenuIndex) else {
                menuPanel.close()
                return
            }
            store.selectedMenuIndex = choices[(currentPosition + 1) % choices.count]
            return
        }

        store.selectedMenuIndex = firstMatch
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

    @objc private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }

    @objc private func quit() { NSApp.terminate(nil) }

    func applicationWillTerminate(_ notification: Notification) {
        hotKey.unregister()
    }
}
