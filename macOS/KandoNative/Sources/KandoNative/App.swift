import AppKit
import SwiftUI

@main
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
            button.action = #selector(toggleMenu)
        }

        hotKey.handler = { [weak self] in self?.toggleMenu() }
        let configuredShortcut = MenuStore.shared.currentMenu?.shortcut ?? ""
        hotKey.register(shortcut: configuredShortcut.isEmpty ? "Control+Space" : configuredShortcut)
    }

    @objc private func toggleMenu() {
        if menuPanel.isVisible { menuPanel.close() } else { menuPanel.show() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKey.unregister()
    }
}
