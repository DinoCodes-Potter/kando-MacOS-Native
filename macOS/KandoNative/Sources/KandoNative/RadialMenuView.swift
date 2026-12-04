import AppKit
import SwiftUI

@MainActor
struct RadialMenuView: View {
    @ObservedObject var store: MenuStore
    @ObservedObject private var themeEngine = NativeThemeSoundEngine.shared
    @ObservedObject private var generalStore = NativeGeneralSettingsStore.shared
    @StateObject private var gamepad = NativeGamepadManager()
    let isPanelVisible: () -> Bool
    let onClose: () -> Void
    let onOpenSubmenu: (Double) -> Void
    let onCloseSubmenu: () -> Void
    let onResetSubmenus: () -> Void

    @State private var path: [Int] = []
    @State private var hoveredID: UUID?
    @State private var dragStart: CGPoint?
    @FocusState private var hasKeyboardFocus: Bool

    private var innerRadius: CGFloat {
        max(12, CGFloat(generalStore.settings.centerDeadZone))
    }
    private var outerRadius: CGFloat {
        let configured = generalStore.settings.maxSelectionRadius
        return configured > 0 ? min(207, max(innerRadius + 12, CGFloat(configured))) : 207
    }

    private var activeNode: KandoMenuItem? {
        path.isEmpty ? store.currentMenu?.root : store.item(at: path)
    }

    private var items: [KandoMenuItem] { activeNode?.children ?? [] }

    private var parentAngle: Double? {
        guard let selectedIndex = path.last else { return nil }
        let parentPath = Array(path.dropLast())
        let siblings = store.children(at: parentPath)
        guard siblings.indices.contains(selectedIndex) else { return nil }
        let selectedBearing = MenuLayout.itemAngles(for: siblings)[selectedIndex]
        return (selectedBearing + 180).truncatingRemainder(dividingBy: 360)
    }

    var body: some View {
        GeometryReader { proxy in
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let angles = MenuLayout.itemAngles(for: items, parentAngle: parentAngle)
            let wedges = MenuLayout.wedges(for: angles, parentAngle: parentAngle)

            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().fill(Color(kandoHex: themeEngine.theme.background)))
                    .overlay(Circle().stroke(Color(kandoHex: themeEngine.theme.separator), lineWidth: 1))
                    .shadow(color: .black.opacity(0.30), radius: 26, y: 10)

                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    let itemWedge = wedges[index]
                    let start = itemWedge.start - 90
                    let end = itemWedge.end - 90
                    let middle = itemWedge.center - 90
                    let radians = middle * .pi / 180
                    let labelRadius = (innerRadius + outerRadius) / 2
                    let labelPoint = CGPoint(
                        x: center.x + labelRadius * cos(radians),
                        y: center.y + labelRadius * sin(radians)
                    )
                    let isHovered = hoveredID == item.id
                    let quickSelectKey = item.type == .submenu
                        ? item.openWorkflow?.quickSelectKey
                        : item.selectWorkflow?.quickSelectKey
                    let shape = PieSlice(
                        startDegrees: start,
                        endDegrees: end,
                        innerRadius: innerRadius,
                        outerRadius: outerRadius
                    )

                    shape
                        .fill(Color(kandoHex: isHovered ? themeEngine.theme.selectedWedge : themeEngine.theme.wedge))
                        .overlay {
                            if generalStore.settings.enableSelectionWedges || themeEngine.theme.drawWedgeSeparators == true {
                                shape.stroke(Color(kandoHex: themeEngine.theme.separator), lineWidth: 1)
                            }
                        }
                        .contentShape(shape)
                        .onHover { hovering in
                            withAnimation(
                                generalStore.settings.enableMenuAnimations ? .easeOut(duration: 0.10) : nil
                            ) {
                                hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
                            }
                            if hovering {
                                if generalStore.settings.enablePointerReactiveEffects {
                                    if generalStore.settings.enablePointerReactiveEffects {
            themeEngine.play(item.type == .submenu ? "hoverSubmenu" : "hoverButton")
        }
                                }
                                runWorkflow(item.hoverWorkflow)
                                if store.currentMenu?.hoverMode == true &&
                                    !generalStore.settings.hoverModeNeedsConfirmation {
                                    select(item, index: index)
                                }
                            }
                        }
                        .accessibilityElement()
                        .accessibilityLabel(item.name)
                        .accessibilityHint(item.type == .submenu ? "Opens submenu" : "Runs this menu item")
                        .accessibilityAddTraits(.isButton)
                        .onTapGesture { select(item, index: index) }

                    VStack(spacing: 7) {
                        Image(systemName: Self.symbol(for: item.icon))
                            .font(.system(size: 22, weight: .medium))
                        Text(item.name)
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if generalStore.settings.drawQuickSelectKey, let quickSelectKey {
                            Text(quickSelectKey.uppercased())
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .underline(generalStore.settings.underlineQuickSelectKey)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(Color(kandoHex: isHovered ? themeEngine.theme.selectedText : themeEngine.theme.text))
                    .frame(width: 82, height: 58)
                    .position(labelPoint)
                    .allowsHitTesting(false)
                }

                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().fill(Color(kandoHex: themeEngine.theme.center)))
                    .overlay(Circle().stroke(Color(kandoHex: themeEngine.theme.separator), lineWidth: 1))
                    .frame(width: innerRadius * 2, height: innerRadius * 2)
                    .overlay {
                        VStack(spacing: 4) {
                            Image(systemName: path.isEmpty ? "circle.grid.3x3.fill" : "arrow.uturn.backward")
                                .font(.system(size: 21, weight: .semibold))
                            Text(path.isEmpty ? (activeNode?.name ?? "Kando") : "Back")
                                .font(.system(size: 10, weight: .bold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(Color(kandoHex: themeEngine.theme.text))
                    }
                    .contentShape(Circle())
                    .accessibilityElement()
                    .accessibilityLabel(path.isEmpty ? (activeNode?.name ?? "Kando") : "Back")
                    .accessibilityAddTraits(.isButton)
                    .onHover { hovering in
                        if hovering && generalStore.settings.enablePointerReactiveEffects {
                            themeEngine.play(path.isEmpty ? "hoverCenter" : "hoverParent")
                        }
                    }
                    .onTapGesture { activateCenter() }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .focusable()
            .focused($hasKeyboardFocus)
            .onAppear {
                hasKeyboardFocus = !generalStore.settings.keepInputFocus
                if generalStore.settings.enableGamepad { gamepad.start() }
                gamepad.onDirection = { x, y in
                    guard generalStore.settings.enableGamepad, isPanelVisible(), hypot(x, y) > 0.25 else { return }
                    let angle = (atan2(x, y) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
                    moveSelection(toAngle: angle, wedges: wedges)
                }
                gamepad.onPrimary = {
                    guard generalStore.settings.enableGamepad, isPanelVisible() else { return }
                    if let index = items.firstIndex(where: { $0.id == hoveredID }) {
                        select(items[index], index: index)
                    } else {
                        activateCenter()
                    }
                }
                gamepad.onSecondary = {
                    guard generalStore.settings.enableGamepad, isPanelVisible() else { return }
                    goBack()
                }
            }
            .onDisappear { gamepad.stop() }
            .onChange(of: generalStore.settings.enableGamepad) { enabled in
                if enabled { gamepad.start() } else { gamepad.stop() }
            }
            .onChange(of: generalStore.settings.keepInputFocus) { keepFocus in
                hasKeyboardFocus = !keepFocus
            }
            .onMoveCommand { direction in moveSelection(direction, wedges: wedges) }
            .onExitCommand {
                goBack()
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: max(1, generalStore.settings.dragThreshold), coordinateSpace: .local)
                    .onChanged { value in
                        guard generalStore.settings.enableMarkingMode else { return }
                        if dragStart == nil { dragStart = value.startLocation }
                        guard let start = dragStart,
                              hypot(start.x - center.x, start.y - center.y) < innerRadius * 1.45,
                              let index = itemIndex(at: value.location, center: center, wedges: wedges),
                              items.indices.contains(index) else { return }
                        withAnimation(.easeOut(duration: 0.08)) {
                            hoveredID = items[index].id
                        }
                    }
                    .onEnded { value in
                        defer { dragStart = nil }
                        guard generalStore.settings.enableMarkingMode else { return }
                        guard let start = dragStart,
                              hypot(start.x - center.x, start.y - center.y) < innerRadius * 1.45,
                              let index = itemIndex(at: value.location, center: center, wedges: wedges),
                              items.indices.contains(index) else { return }
                        select(items[index], index: index)
                    }
            )
        }
        .frame(width: 440, height: 440)
        .padding(12)
        .background {
            NativeInputMonitor(
                isActive: isPanelVisible,
                onScroll: { delta in handleScroll(delta) },
                onKeyDown: { key in handleQuickSelect(key) },
                onMouseButton: { button in handleMouseButton(button) }
            )
            .frame(width: 0, height: 0)
        }
        .animation(
            generalStore.settings.enableMenuAnimations ? .spring(response: 0.22, dampingFraction: 0.84) : nil,
            value: path
        )
        .onChange(of: store.selectedMenuIndex) { _ in
            path = []
            hoveredID = nil
            onResetSubmenus()
            themeEngine.play("openMenu")
        }
    }

    private func itemIndex(at point: CGPoint, center: CGPoint, wedges: [MenuWedge]) -> Int? {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = hypot(dx, dy)
        guard distance >= innerRadius, distance <= outerRadius else { return nil }
        let maximumSelection = generalStore.settings.maxSelectionRadius
        if maximumSelection > 0, distance > maximumSelection { return nil }

        // Convert screen coordinates back into Kando's convention: 0° at the top.
        let screenAngle = atan2(dy, dx) * 180 / .pi
        let kandoAngle = (screenAngle + 90 + 360).truncatingRemainder(dividingBy: 360)
        return wedges.first(where: { $0.contains(kandoAngle) })?.index
    }

    private func select(_ item: KandoMenuItem, index: Int) {
        if item.type == .submenu {
            let angles = MenuLayout.itemAngles(for: items, parentAngle: parentAngle)
            let wedges = MenuLayout.wedges(for: angles, parentAngle: parentAngle)
            let angle = wedges.indices.contains(index) ? wedges[index].center : angles[index]
            onOpenSubmenu(angle)
            if let workflow = item.openWorkflow { runWorkflow(workflow) }
            path.append(index)
            hoveredID = nil
            return
        }
        themeEngine.play("selectButton")
        runWorkflow(item.selectWorkflow)
    }

    private func activateCenter() {
        if !path.isEmpty {
            goBack()
            return
        }
        themeEngine.play("activateMenu")
        runWorkflow(activeNode?.activateWorkflow)
    }

    private func goBack() {
        guard !path.isEmpty else {
            onClose()
            return
        }
        path.removeLast()
        hoveredID = nil
        onCloseSubmenu()
    }

    private func handleQuickSelect(_ key: String) {
        let normalized = key.lowercased()
        guard let index = items.firstIndex(where: { item in
            let shortcut = item.type == .submenu
                ? item.openWorkflow?.quickSelectKey
                : item.selectWorkflow?.quickSelectKey
            return shortcut?.lowercased() == normalized
        }) else { return }
        select(items[index], index: index)
    }

    private func handleScroll(_ delta: CGFloat) {
        guard abs(delta) > 0.1 else { return }
        let isUp = delta > 0
        let workflow: KandoWorkflow?
        if let hoveredID, let item = items.first(where: { $0.id == hoveredID }) {
            workflow = isUp ? item.scrollUpWorkflow : item.scrollDownWorkflow
        } else {
            workflow = isUp ? activeNode?.scrollUpWorkflow : activeNode?.scrollDownWorkflow
        }
        themeEngine.play(isUp ? "scrollUp" : "scrollDown")
        runWorkflow(workflow)
    }

    private func handleMouseButton(_ button: Int) {
        let behaviour: String
        switch button {
        case 1: behaviour = generalStore.settings.rightMouseButtonBehavior
        case 2: behaviour = generalStore.settings.middleMouseButtonBehavior
        default: return
        }

        switch behaviour {
        case "nothing":
            return
        case "close":
            onClose()
        case "select-parent":
            goBack()
        case "select":
            if let hoveredID, let index = items.firstIndex(where: { $0.id == hoveredID }) {
                select(items[index], index: index)
            } else {
                activateCenter()
            }
        default:
            return
        }
    }

    private func moveSelection(_ direction: MoveCommandDirection, wedges: [MenuWedge]) {
        let directionAngle: Double
        switch direction {
        case .up: directionAngle = 0
        case .right: directionAngle = 90
        case .down: directionAngle = 180
        case .left: directionAngle = 270
        @unknown default: return
        }
        moveSelection(toAngle: directionAngle, wedges: wedges)
    }

    private func moveSelection(toAngle angle: Double, wedges: [MenuWedge]) {
        guard !items.isEmpty,
              let candidate = wedges.min(by: {
                  angularDistance($0.center, angle) < angularDistance($1.center, angle)
              }),
              items.indices.contains(candidate.index) else { return }
        let item = items[candidate.index]
        guard hoveredID != item.id else { return }
        hoveredID = item.id
        themeEngine.play(item.type == .submenu ? "hoverSubmenu" : "hoverButton")
    }

    private func angularDistance(_ lhs: Double, _ rhs: Double) -> Double {
        let difference = abs((lhs - rhs).truncatingRemainder(dividingBy: 360))
        return min(difference, 360 - difference)
    }

    private func runWorkflow(_ workflow: KandoWorkflow?) {
        ActionExecutor.run(
            workflow,
            store: store,
            onClose: onClose,
            onCloseSubmenu: {
                if !path.isEmpty {
                    path.removeLast()
                    hoveredID = nil
                    onCloseSubmenu()
                }
            }
        )
    }

    private static func symbol(for icon: String) -> String {
        let leaf = URL(fileURLWithPath: icon).deletingPathExtension().lastPathComponent
        let map: [String: String] = [
            "internet": "globe", "web": "globe", "file-manager": "folder",
            "folder": "folder", "command": "terminal", "terminal": "terminal",
            "music": "music.note", "settings": "gearshape", "mail": "envelope",
            "close-menu-item": "xmark", "favorite": "star", "browser": "globe"
        ]
        if let mapped = map[leaf] { return mapped }
        return NSImage(systemSymbolName: leaf, accessibilityDescription: nil) == nil ? "app" : leaf
    }
}

private struct PieSlice: Shape {
    let startDegrees: Double
    let endDegrees: Double
    let innerRadius: CGFloat
    let outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(outerRadius, min(rect.width, rect.height) / 2)
        let inner = min(innerRadius, outer)
        var path = Path()
        path.addArc(center: center, radius: outer, startAngle: .degrees(startDegrees), endAngle: .degrees(endDegrees), clockwise: false)
        path.addArc(center: center, radius: inner, startAngle: .degrees(endDegrees), endAngle: .degrees(startDegrees), clockwise: true)
        path.closeSubpath()
        return path
    }
}
