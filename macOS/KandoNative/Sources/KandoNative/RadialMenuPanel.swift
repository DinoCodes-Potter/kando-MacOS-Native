import AppKit
import CoreGraphics
import SwiftUI

@MainActor
final class RadialMenuPanel: NSPanel {
    private var submenuOffsets: [NSPoint] = []
    private var openingPointerPosition: NSPoint?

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
            onClose: { [weak self] in self?.close() },
            onOpenSubmenu: { [weak self] angle in self?.openSubmenu(at: angle) },
            onCloseSubmenu: { [weak self] in self?.closeSubmenu() },
            onResetSubmenus: { [weak self] in self?.resetSubmenus() }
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

        resetSubmenus()
        openingPointerPosition = pointer
        setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: false)
        orderFrontRegardless()
        if !NativeGeneralSettingsStore.shared.settings.keepInputFocus {
            makeKey()
        }
        NativeThemeSoundEngine.shared.play("openMenu")
    }

    /// In unanchored mode, move the next submenu's centre to the selected parent item.
    /// Store the actual clamped offset so the parent position can be restored exactly.
    func openSubmenu(at angle: Double) {
        guard MenuStore.shared.currentMenu?.anchored != true else {
            submenuOffsets.append(.zero)
            NativeThemeSoundEngine.shared.play("openSubmenu")
            return
        }
        let radius = CGFloat(NativeGeneralSettingsStore.shared.settings.minParentDistance)
        let radians = (angle - 90) * .pi / 180
        let dx = radius * cos(radians)
        let dy = -radius * sin(radians)
        let oldOrigin = frame.origin

        guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(frame) }) ?? NSScreen.main else {
            submenuOffsets.append(.zero)
            return
        }
        let visible = screen.visibleFrame
        let desired = NSPoint(x: oldOrigin.x + dx, y: oldOrigin.y + dy)
        let x = min(max(desired.x, visible.minX), max(visible.minX, visible.maxX - frame.width))
        let y = min(max(desired.y, visible.minY), max(visible.minY, visible.maxY - frame.height))
        let nextOrigin = NSPoint(x: x, y: y)
        submenuOffsets.append(NSPoint(x: nextOrigin.x - oldOrigin.x, y: nextOrigin.y - oldOrigin.y))
        setFrameOrigin(nextOrigin)
        NativeThemeSoundEngine.shared.play("openSubmenu")
    }

    func closeSubmenu() {
        guard let offset = submenuOffsets.popLast() else { return }
        setFrameOrigin(NSPoint(x: frame.origin.x - offset.x, y: frame.origin.y - offset.y))
        NativeThemeSoundEngine.shared.play("closeSubmenu")
    }

    func resetSubmenus() {
        while let offset = submenuOffsets.popLast() {
            setFrameOrigin(NSPoint(x: frame.origin.x - offset.x, y: frame.origin.y - offset.y))
        }
    }

    override func close() {
        let wasVisible = isVisible
        if wasVisible { NativeThemeSoundEngine.shared.play("close") }
        super.close()

        let settings = NativeGeneralSettingsStore.shared.settings
        if wasVisible, settings.returnPointerToMenuOpeningPosition,
           let openingPointerPosition {
            let primaryFrame = NSScreen.screens.first(where: { $0.frame.origin == .zero })?.frame
                ?? NSScreen.screens.first?.frame
                ?? .zero
            let quartzPoint = CGPoint(
                x: openingPointerPosition.x - primaryFrame.minX,
                y: primaryFrame.maxY - openingPointerPosition.y
            )
            CGWarpMouseCursorPosition(quartzPoint)
        }
        openingPointerPosition = nil
    }

    override func resignKey() {
        super.resignKey()
        let settings = NativeGeneralSettingsStore.shared.settings
        guard isVisible, settings.hideOnFocusOut, !settings.keepInputFocus else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isVisible, !self.isKeyWindow else { return }
            self.close()
        }
    }

    override var canBecomeKey: Bool {
        !NativeGeneralSettingsStore.shared.settings.keepInputFocus
    }
    override var canBecomeMain: Bool { false }
}
