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
        contentView = NSHostingView(rootView: RadialMenuView(store: MenuStore.shared) { [weak self] in
            self?.close()
        })
    }

    func show() {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let pointer = NSEvent.mouseLocation
        let visible = screen.visibleFrame
        let x = min(max(pointer.x - frame.width / 2, visible.minX), visible.maxX - frame.width)
        let y = min(max(pointer.y - frame.height / 2, visible.minY), visible.maxY - frame.height)
        setFrameOrigin(NSPoint(x: x, y: y))
        orderFrontRegardless()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
