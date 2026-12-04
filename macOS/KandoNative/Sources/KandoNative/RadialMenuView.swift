import SwiftUI

struct RadialMenuView: View {
    let onSelect: (MenuItem) -> Void
    @State private var hoveredID: String?
    private let items = MenuItem.examples
    private let radius: CGFloat = 142

    var body: some View {
        GeometryReader { proxy in
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            ZStack {
                Circle().fill(.ultraThinMaterial)
                    .overlay(Circle().stroke(.white.opacity(0.18), lineWidth: 1))
                    .shadow(color: .black.opacity(0.28), radius: 24, y: 10)
                Circle().fill(.black.opacity(0.16)).frame(width: 104, height: 104)
                    .overlay {
                        VStack(spacing: 4) {
                            Image(systemName: "circle.grid.3x3.fill").font(.system(size: 25, weight: .medium))
                            Text("Kando").font(.system(size: 12, weight: .semibold))
                        }.foregroundStyle(.primary)
                    }
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    let angle = (Double(index) / Double(items.count)) * 2 * .pi - .pi / 2
                    let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
                    Button { onSelect(item) } label: {
                        VStack(spacing: 7) {
                            Image(systemName: item.symbol).font(.system(size: 22, weight: .medium))
                                .frame(width: 54, height: 54)
                                .background(hoveredID == item.id ? Color.accentColor : Color.primary.opacity(0.09), in: Circle())
                            Text(item.title).font(.system(size: 11, weight: .medium)).lineLimit(1)
                        }
                        .foregroundStyle(.primary).frame(width: 82, height: 88).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID) }
                    .position(point)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(width: 440, height: 440)
        .padding(12)
    }
}
