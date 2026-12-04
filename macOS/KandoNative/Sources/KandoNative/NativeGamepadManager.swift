import Combine
import Foundation
import GameController

@MainActor
final class NativeGamepadManager: ObservableObject {
    var onDirection: ((CGFloat, CGFloat) -> Void)?
    var onPrimary: (() -> Void)?
    var onSecondary: (() -> Void)?

    private var observers: [NSObjectProtocol] = []
    private var connectedControllers: Set<ObjectIdentifier> = []

    func start() {
        guard observers.isEmpty else { return }
        observers.append(NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect, object: nil, queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            Task { @MainActor in self?.configure(controller) }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect, object: nil, queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            Task { @MainActor in self?.connectedControllers.remove(ObjectIdentifier(controller)) }
        })
        GCController.controllers().forEach(configure)
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        connectedControllers.removeAll()
    }

    private func configure(_ controller: GCController) {
        let identifier = ObjectIdentifier(controller)
        guard connectedControllers.insert(identifier).inserted else { return }

        if let gamepad = controller.extendedGamepad {
            gamepad.dpad.valueChangedHandler = { [weak self] _, x, y in
                Task { @MainActor in self?.onDirection?(CGFloat(x), CGFloat(y)) }
            }
            gamepad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in
                guard hypot(x, y) > 0.35 else { return }
                Task { @MainActor in self?.onDirection?(CGFloat(x), CGFloat(y)) }
            }
            gamepad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
                guard pressed else { return }
                Task { @MainActor in self?.onPrimary?() }
            }
            gamepad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
                guard pressed else { return }
                Task { @MainActor in self?.onSecondary?() }
            }
        } else if let gamepad = controller.microGamepad {
            gamepad.dpad.valueChangedHandler = { [weak self] _, x, y in
                Task { @MainActor in self?.onDirection?(CGFloat(x), CGFloat(y)) }
            }
            gamepad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
                guard pressed else { return }
                Task { @MainActor in self?.onPrimary?() }
            }
            gamepad.buttonX?.pressedChangedHandler = { [weak self] _, _, pressed in
                guard pressed else { return }
                Task { @MainActor in self?.onSecondary?() }
            }
        }
    }
}
