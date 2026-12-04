import AppKit
import SwiftUI

/// Small lifecycle-managed local event tap used only while the radial menu view exists.
/// It keeps scroll-wheel and quick-select handling native and avoids polling.
struct NativeInputMonitor: NSViewRepresentable {
    var onScroll: (CGFloat) -> Void
    var onKeyDown: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onScroll: onScroll, onKeyDown: onKeyDown)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.install()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onScroll = onScroll
        context.coordinator.onKeyDown = onKeyDown
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.uninstall()
    }

    final class Coordinator {
        var onScroll: (CGFloat) -> Void
        var onKeyDown: (String) -> Void
        private var monitor: Any?

        init(onScroll: @escaping (CGFloat) -> Void, onKeyDown: @escaping (String) -> Void) {
            self.onScroll = onScroll
            self.onKeyDown = onKeyDown
        }

        func install() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .keyDown]) { [weak self] event in
                guard let self else { return event }
                switch event.type {
                case .scrollWheel:
                    self.onScroll(event.scrollingDeltaY)
                case .keyDown:
                    if let characters = event.charactersIgnoringModifiers, !characters.isEmpty {
                        self.onKeyDown(characters)
                    }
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
