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

    private var selectedAngles: [Double] {
        var result: [Double] = []
        for depth in path.indices {
            let siblings = store.children(at: Array(path.prefix(depth)))
            let selectedIndex = path[depth]
            guard siblings.indices.contains(selectedIndex) else { break }
            let parentBearing = result.last.map { ($0 + 180).truncatingRemainder(dividingBy: 360) }
            let angles = MenuLayout.itemAngles(for: siblings, parentAngle: parentBearing)
            result.append(angles[selectedIndex])
        }
        return result
    }

    private var parentAngle: Double? {
        selectedAngles.last.map { ($0 + 180).truncatingRemainder(dividingBy: 360) }
    }

    var body: some View {
        GeometryReader { proxy in
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let angles = MenuLayout.itemAngles(for: items, parentAngle: parentAngle)
            let wedges = MenuLayout.wedges(for: angles, parentAngle: parentAngle)
            let ancestors = ancestorNodes(center: center)
            let showWedges = generalStore.settings.enableSelectionWedges ||
                themeEngine.theme.drawSelectionWedges == true

            ZStack {
                // Kando's default theme uses a transparent canvas with a faint annular
                // selection overlay — not a solid disk behind the entire menu.
                if showWedges {
                    ForEach(Array(wedges.enumerated()), id: \.offset) { index, wedge in
                        let isHovered = items.indices.contains(index) && hoveredID == items[index].id
                        let shape = PieSlice(
                            startDegrees: wedge.start - 90,
                            endDegrees: wedge.end - 90,
                            innerRadius: 100,
                            outerRadius: 160
                        )
                        shape
                            .fill(Color.black.opacity(isHovered ? 0.10 : 0.20))
                            .overlay {
                                if themeEngine.theme.drawWedgeSeparators == true {
                                    shape.stroke(Color(kandoHex: themeEngine.theme.separator), lineWidth: 0.8)
                                }
                            }
                            .allowsHitTesting(false)
                    }
                }

                // The invisible selection areas follow Kando's angular hit-testing model.
                ForEach(Array(wedges.enumerated()), id: \.offset) { index, wedge in
                    if items.indices.contains(index) {
                        let item = items[index]
                        let shape = PieSlice(
                            startDegrees: wedge.start - 90,
                            endDegrees: wedge.end - 90,
                            innerRadius: innerRadius,
                            outerRadius: outerRadius
                        )
                        shape
                            .fill(Color.black.opacity(0.001))
                            .contentShape(shape)
                            .onHover { hovering in updateHovered(hovering, item: item, index: index) }
                            .onTapGesture { select(item, index: index) }
                    }
                }

                // Draw the active submenu's ancestry and the tiny grandchild markers.
                // Kando keeps these visible while the selected submenu moves to the center.
                ForEach(Array(ancestors.enumerated()), id: \.offset) { depth, ancestor in
                    let nextCenter = depth + 1 < ancestors.count ? ancestors[depth + 1].center : center
                    Path { path in
                        path.move(to: ancestor.center)
                        path.addLine(to: nextCenter)
                    }
                    .stroke(
                        Color(kandoHex: themeEngine.theme.separator),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .allowsHitTesting(false)

                    ForEach(Array(ancestor.siblings.enumerated()), id: \.offset) { childIndex, _ in
                        if childIndex != ancestor.selectedIndex,
                           ancestor.angles.indices.contains(childIndex) {
                            let radians = (ancestor.angles[childIndex] - 90) * .pi / 180
                            Circle()
                                .fill(Color(kandoHex: themeEngine.theme.separator))
                                .frame(width: 15, height: 15)
                                .position(
                                    x: ancestor.center.x + 25 * cos(radians),
                                    y: ancestor.center.y + 25 * sin(radians)
                                )
                                .allowsHitTesting(false)
                        }
                    }

                    ZStack {
                        Circle()
                            .fill(Color(kandoHex: themeEngine.theme.background))
                        Circle()
                            .stroke(Color(kandoHex: themeEngine.theme.separator), lineWidth: 1)
                        Image(systemName: Self.symbol(for: ancestor.item.icon))
                            .font(.system(size: 25, weight: .medium))
                            .foregroundStyle(Color(kandoHex: themeEngine.theme.text))
                    }
                    .frame(width: 50, height: 50)
                    .shadow(color: .black.opacity(0.5), radius: 5, x: 2, y: 2)
                    .position(ancestor.center)
                    .contentShape(Circle())
                    .onTapGesture { goBack() }
                    .accessibilityElement()
                    .accessibilityLabel(ancestor.item.name)
                    .accessibilityHint("Returns to the parent menu")
                }

                // The active menu's children are circular icon buttons, not labels placed
                // inside large pie slices. This mirrors Kando's default theme geometry.
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    let angle = angles[index]
                    let radians = (angle - 90) * .pi / 180
                    let directionX = cos(radians)
                    let directionY = sin(radians)
                    let point = CGPoint(
                        x: center.x + 100 * directionX,
                        y: center.y + 100 * directionY
                    )
                    let isHovered = hoveredID == item.id
                    let quickSelectKey = item.type == .submenu
                        ? (item.openWorkflow?.quickSelectKey ?? String(index + 1))
                        : (item.selectWorkflow?.quickSelectKey ?? String(index + 1))

                    ZStack {
                        Circle()
                            .fill(Color(kandoHex: isHovered ? themeEngine.theme.selectedWedge : themeEngine.theme.background))
                        Circle()
                            .stroke(Color(kandoHex: themeEngine.theme.separator), lineWidth: 1)
                        Image(systemName: Self.symbol(for: item.icon))
                            .font(.system(size: 25, weight: .medium))
                            .foregroundStyle(Color(kandoHex: themeEngine.theme.text))
                    }
                    .frame(width: 50, height: 50)
                    .shadow(color: .black.opacity(0.5), radius: 5, x: 2, y: 2)
                    .scaleEffect(isHovered ? 1.15 : 1)
                    .position(point)
                    .contentShape(Circle())
                    .onHover { hovering in updateHovered(hovering, item: item, index: index) }
                    .onTapGesture { select(item, index: index) }
                    .accessibilityElement()
                    .accessibilityLabel(item.name)
                    .accessibilityHint(item.type == .submenu ? "Opens submenu" : "Runs this menu item")
                    .accessibilityAddTraits(.isButton)

                    if generalStore.settings.drawQuickSelectKey {
                        Text(quickSelectKey.uppercased())
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(kandoHex: themeEngine.theme.text))
                            .frame(width: 20, height: 20)
                            .background(Color(kandoHex: themeEngine.theme.selectedWedge), in: Circle())
                            .overlay(Circle().stroke(Color(kandoHex: themeEngine.theme.separator), lineWidth: 1))
                            .shadow(color: .black.opacity(0.4), radius: 3, x: 1, y: 1)
                            .position(
                                x: point.x - 26 * directionX,
                                y: point.y - 26 * directionY
                            )
                            .allowsHitTesting(false)
                    }
                }

                // The active item is always the 100px center node. Kando's center text
                // replaces its icon while a child is hovered.
                ZStack {
                    Circle()
                        .fill(Color(kandoHex: themeEngine.theme.background))
                    Circle()
                        .stroke(Color(kandoHex: themeEngine.theme.separator), lineWidth: 1)
                    if let hoveredItem = items.first(where: { $0.id == hoveredID }),
                       themeEngine.theme.drawCenterText != false {
                        Text(hoveredItem.name)
                            .font(.system(size: 16, weight: .regular))
                            .lineSpacing(2)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color(kandoHex: themeEngine.theme.text))
                            .frame(width: 90)
                    } else if let activeNode {
                        Image(systemName: Self.symbol(for: activeNode.icon))
                            .font(.system(size: 48, weight: .medium))
                            .foregroundStyle(Color(kandoHex: themeEngine.theme.text))
                    }
                }
                .frame(width: 100, height: 100)
                .shadow(color: .black.opacity(0.5), radius: 5, x: 2, y: 2)
                .position(center)
                .contentShape(Circle())
                .onHover { hovering in
                    if hovering && generalStore.settings.enablePointerReactiveEffects {
                        themeEngine.play(path.isEmpty ? "hoverCenter" : "hoverParent")
                    }
                }
                .onTapGesture { activateCenter() }
                .accessibilityElement()
                .accessibilityLabel(activeNode?.name ?? "Kando")
                .accessibilityAddTraits(.isButton)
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
            .onExitCommand { goBack() }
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
            generalStore.settings.enableMenuAnimations ? .spring(response: 0.25, dampingFraction: 0.78) : nil,
            value: path
        )
        .onChange(of: store.selectedMenuIndex) { _ in
            path = []
            hoveredID = nil
            onResetSubmenus()
            themeEngine.play("openMenu")
        }
    }

    private func ancestorNodes(center: CGPoint) -> [(item: KandoMenuItem, center: CGPoint, siblings: [KandoMenuItem], selectedIndex: Int, angles: [Double])] {
        var result: [(item: KandoMenuItem, center: CGPoint, siblings: [KandoMenuItem], selectedIndex: Int, angles: [Double])] = []
        var point = center

        for depth in path.indices {
            guard selectedAngles.indices.contains(depth) else { break }
            let siblings = store.children(at: Array(path.prefix(depth)))
            let selectedIndex = path[depth]
            guard siblings.indices.contains(selectedIndex) else { break }

            let parentBearing = depth == 0
                ? nil
                : (selectedAngles[depth - 1] + 180).truncatingRemainder(dividingBy: 360)
            let angles = MenuLayout.itemAngles(for: siblings, parentAngle: parentBearing)
            let reverseBearing = (selectedAngles[depth] + 180).truncatingRemainder(dividingBy: 360)
            let radians = (reverseBearing - 90) * .pi / 180
            point = CGPoint(x: point.x + 100 * cos(radians), y: point.y + 100 * sin(radians))

            let parentItem = depth == 0
                ? store.currentMenu?.root
                : store.item(at: Array(path.prefix(depth)))
            if let parentItem {
                result.append((
                    item: parentItem,
                    center: point,
                    siblings: siblings,
                    selectedIndex: selectedIndex,
                    angles: angles
                ))
            }
        }
        return result
    }

    private func updateHovered(_ hovering: Bool, item: KandoMenuItem, index: Int) {
        if hovering {
            let changed = hoveredID != item.id
            withAnimation(
                generalStore.settings.enableMenuAnimations ? .easeOut(duration: 0.10) : nil
            ) {
                hoveredID = item.id
            }
            if changed {
                if generalStore.settings.enablePointerReactiveEffects {
                    themeEngine.play(item.type == .submenu ? "hoverSubmenu" : "hoverButton")
                }
                runWorkflow(item.hoverWorkflow)
                if store.currentMenu?.hoverMode == true &&
                    !generalStore.settings.hoverModeNeedsConfirmation {
                    select(item, index: index)
                }
            }
        } else if hoveredID == item.id {
            hoveredID = nil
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
