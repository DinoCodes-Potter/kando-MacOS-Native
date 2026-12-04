import AppKit
import SwiftUI

@MainActor
final class RadialMenuPanel: NSPanel {
    init() {
        let size = NSSize(width: 464, height: 464)
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        becomesKeyOnlyIfNeeded = false
        contentView = NSHostingView(rootView: RadialMenuView(
            store: MenuStore.shared,
            isPanelVisible: { [weak self] in self?.isVisible == true },
            onClose: { [weak self] in self?.close() }
        ))
        setAccessibilityLabel("Kando radial menu")
        setAccessibilityRole(.window)
    }

    /// Places the menu on the display containing the pointer, or at the configured
    /// normalized position for a fixed-position menu. NSWindow coordinates are points,
    /// so AppKit automatically handles each monitor's backing scale factor.
    func show() {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else {
            return
        }

        let visible = screen.visibleFrame
        let menu = MenuStore.shared.currentMenu
        let width = min(frame.width, visible.width)
        let height = min(frame.height, visible.height)
        var origin: NSPoint

        if menu?.useFixedPosition == true, let position = menu?.fixedMenuPosition {
            let x = visible.minX + visible.width * position.x - width / 2
            let y = visible.maxY - visible.height * position.y - height / 2
            origin = NSPoint(x: x, y: y)
        } else {
            origin = NSPoint(x: pointer.x - width / 2, y: pointer.y - height / 2)
        }

        origin.x = min(max(origin.x, visible.minX), max(visible.minX, visible.maxX - width))
        origin.y = min(max(origin.y, visible.minY), max(visible.minY, visible.maxY - height))

        setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: false)
        orderFrontRegardless()
        makeKey()
    }

    override func close() {
        if isVisible { NativeThemeSoundEngine.shared.play("close") }
        super.close()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
