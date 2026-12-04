import AppKit
import SwiftUI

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
        contentView = NSHostingView(rootView: RadialMenuView { [weak self] item in
            ActionExecutor.run(item)
            self?.close()
        })
    }

    func show() {
        guard let screen = NSScreen.main else { return }
        setFrameOrigin(NSPoint(x: screen.visibleFrame.midX - frame.width / 2, y: screen.visibleFrame.midY - frame.height / 2))
        orderFrontRegardless()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
