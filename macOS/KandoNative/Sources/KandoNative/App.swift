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
        store.onShortcutChange = { [weak self] in self?.registerConfiguredShortcut() }
        registerConfiguredShortcut()
    }

    private func registerConfiguredShortcut() {
        let shortcut = MenuStore.shared.currentMenu?.shortcut ?? ""
        hotKey.register(shortcut: shortcut.isEmpty ? "Control+Space" : shortcut)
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
        if menuPanel.isVisible { menuPanel.close() } else { menuPanel.show() }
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
