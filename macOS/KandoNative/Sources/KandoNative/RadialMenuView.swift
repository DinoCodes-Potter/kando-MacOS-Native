import AppKit
import SwiftUI

@MainActor
struct RadialMenuView: View {
    @ObservedObject var store: MenuStore
    let onClose: () -> Void

    @State private var path: [Int] = []
    @State private var hoveredID: UUID?
    @State private var dragStart: CGPoint?

    private let innerRadius: CGFloat = 57
    private let outerRadius: CGFloat = 207

    private var activeNode: KandoMenuItem? {
        path.isEmpty ? store.currentMenu?.root : store.item(at: path)
    }

    private var items: [KandoMenuItem] { activeNode?.children ?? [] }

    var body: some View {
        GeometryReader { proxy in
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let step = items.isEmpty ? 0 : 360.0 / Double(items.count)

            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().stroke(.white.opacity(0.20), lineWidth: 1))
                    .shadow(color: .black.opacity(0.30), radius: 26, y: 10)

                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    let start = -90.0 + Double(index) * step
                    let end = start + step
                    let middle = (start + end) / 2
                    let radians = middle * .pi / 180
                    let labelRadius = (innerRadius + outerRadius) / 2
                    let labelPoint = CGPoint(
                        x: center.x + labelRadius * cos(radians),
                        y: center.y + labelRadius * sin(radians)
                    )
                    let isHovered = hoveredID == item.id
                    let wedge = PieSlice(startDegrees: start, endDegrees: end, innerRadius: innerRadius, outerRadius: outerRadius)

                    wedge
                        .fill(isHovered ? Color.accentColor.opacity(0.92) : Color.primary.opacity(0.075))
                        .overlay(wedge.stroke(.primary.opacity(0.13), lineWidth: 1))
                        .contentShape(wedge)
                        .onHover { hovering in
                            hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
                        }
                        .onTapGesture { select(item, index: index) }

                    VStack(spacing: 7) {
                        Image(systemName: Self.symbol(for: item.icon))
                            .font(.system(size: 22, weight: .medium))
                        Text(item.name)
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isHovered ? Color.white : Color.primary)
                    .frame(width: 82, height: 58)
                    .position(labelPoint)
                    .allowsHitTesting(false)
                }

                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().stroke(.white.opacity(0.23), lineWidth: 1))
                    .frame(width: innerRadius * 2, height: innerRadius * 2)
                    .overlay {
                        VStack(spacing: 4) {
                            Image(systemName: path.isEmpty ? "circle.grid.3x3.fill" : "arrow.uturn.backward")
                                .font(.system(size: 21, weight: .semibold))
                            Text(path.isEmpty ? (activeNode?.name ?? "Kando") : "Back")
                                .font(.system(size: 10, weight: .bold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(.primary)
                    }
                    .contentShape(Circle())
                    .onTapGesture { activateCenter() }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 2, coordinateSpace: .local)
                        .onChanged { value in
                            if dragStart == nil { dragStart = value.startLocation }
                            guard let start = dragStart,
                                  hypot(start.x - center.x, start.y - center.y) < innerRadius * 1.45,
                                  let index = itemIndex(at: value.location, center: center, count: items.count) else { return }
                            hoveredID = items[index].id
                        }
                        .onEnded { value in
                            defer { dragStart = nil }
                            guard let start = dragStart,
                                  hypot(start.x - center.x, start.y - center.y) < innerRadius * 1.45,
                                  let index = itemIndex(at: value.location, center: center, count: items.count),
                                  items.indices.contains(index) else { return }
                            select(items[index], index: index)
                        }
                )
        }
        .frame(width: 440, height: 440)
        .padding(12)
        .onChange(of: store.selectedMenuIndex) { _ in path = [] }
    }

    private func itemIndex(at point: CGPoint, center: CGPoint, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = hypot(dx, dy)
        guard distance >= innerRadius, distance <= outerRadius else { return nil }
        let degrees = atan2(dy, dx) * 180 / .pi
        let normalized = (degrees + 90 + 360).truncatingRemainder(dividingBy: 360)
        return min(count - 1, Int(normalized / (360.0 / Double(count))))
    }

    private func select(_ item: KandoMenuItem, index: Int) {
        if item.type == .submenu {
            path.append(index)
            hoveredID = nil
            return
        }
        if item.selectWorkflow?.actions.contains(where: { $0.type == "close-submenu" }) == true, !path.isEmpty {
            path.removeLast()
            return
        }
        if ActionExecutor.run(item.selectWorkflow, store: store) { onClose() }
    }

    private func activateCenter() {
        if !path.isEmpty {
            path.removeLast()
            hoveredID = nil
        } else {
            if activeNode?.activateWorkflow?.actions.contains(where: { $0.type == "close-submenu" }) == true, !path.isEmpty {
                path.removeLast()
                return
            }
            if ActionExecutor.run(activeNode?.activateWorkflow, store: store) { onClose() }
        }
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
