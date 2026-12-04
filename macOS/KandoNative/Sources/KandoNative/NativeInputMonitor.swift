import AppKit
import SwiftUI

/// Routes scroll and quick-select events only while the radial panel is the active visible window.
struct NativeInputMonitor: NSViewRepresentable {
    var isActive: () -> Bool
    var onScroll: (CGFloat) -> Void
    var onKeyDown: (String) -> Void
    var onMouseButton: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isActive: isActive, onScroll: onScroll, onKeyDown: onKeyDown, onMouseButton: onMouseButton)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.attach(to: view)
        context.coordinator.install()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.isActive = isActive
        context.coordinator.onScroll = onScroll
        context.coordinator.onKeyDown = onKeyDown
        context.coordinator.onMouseButton = onMouseButton
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.uninstall()
        coordinator.detach()
    }

    final class Coordinator {
        var isActive: () -> Bool
        var onScroll: (CGFloat) -> Void
        var onKeyDown: (String) -> Void
        var onMouseButton: (Int) -> Void
        private weak var hostView: NSView?
        private var monitor: Any?

        init(
            isActive: @escaping () -> Bool,
            onScroll: @escaping (CGFloat) -> Void,
            onKeyDown: @escaping (String) -> Void,
            onMouseButton: @escaping (Int) -> Void
        ) {
            self.isActive = isActive
            self.onScroll = onScroll
            self.onKeyDown = onKeyDown
            self.onMouseButton = onMouseButton
        }

        func attach(to view: NSView) {
            hostView = view
        }

        func detach() {
            hostView = nil
        }

        func install() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .keyDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
                guard let self,
                      self.isActive(),
                      let panelWindow = self.hostView?.window,
                      panelWindow.isVisible,
                      event.window === panelWindow else {
                    return event
                }

                switch event.type {
                case .scrollWheel:
                    self.onScroll(event.scrollingDeltaY)
                case .keyDown:
                    if let characters = event.charactersIgnoringModifiers, !characters.isEmpty {
                        self.onKeyDown(characters)
                    }
                case .rightMouseDown, .otherMouseDown:
                    self.onMouseButton(event.buttonNumber)
                default:
                    break
                }
                return event
            }
        }

        func uninstall() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        deinit {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
    }
}
