import SwiftUI

struct RadialMenuView: View {
    let onSelect: (MenuItem) -> Void
    @State private var hoveredID: String?

    private let items = MenuItem.examples
    private let innerRadius: CGFloat = 58
    private let outerRadius: CGFloat = 202

    var body: some View {
        GeometryReader { proxy in
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let step = 360.0 / Double(items.count)

            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().stroke(.white.opacity(0.2), lineWidth: 1))
                    .shadow(color: .black.opacity(0.28), radius: 24, y: 10)

                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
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

                    PieSlice(startDegrees: start, endDegrees: end, innerRadius: innerRadius, outerRadius: outerRadius)
                        .fill(isHovered ? Color.accentColor.opacity(0.88) : Color.primary.opacity(0.075))
                        .overlay {
                            PieSlice(startDegrees: start, endDegrees: end, innerRadius: innerRadius, outerRadius: outerRadius)
                                .stroke(.primary.opacity(0.12), lineWidth: 1)
                        }
                        .contentShape(PieSlice(startDegrees: start, endDegrees: end, innerRadius: innerRadius, outerRadius: outerRadius))
                        .onHover { hovering in
                            hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
                        }
                        .onTapGesture { onSelect(item) }

                    VStack(spacing: 7) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 23, weight: .medium))
                        Text(item.title)
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isHovered ? Color.white : Color.primary)
                    .frame(width: 82, height: 58)
                    .position(labelPoint)
                    .allowsHitTesting(false)
                }

                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().stroke(.white.opacity(0.22), lineWidth: 1))
                    .frame(width: innerRadius * 2, height: innerRadius * 2)
                    .overlay {
                        VStack(spacing: 4) {
                            Image(systemName: "circle.grid.3x3.fill")
                                .font(.system(size: 22, weight: .medium))
                            Text("Kando")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(.primary)
                    }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(width: 440, height: 440)
        .padding(12)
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
        let start = Angle.degrees(startDegrees)
        let end = Angle.degrees(endDegrees)

        var path = Path()
        path.addArc(center: center, radius: outer, startAngle: start, endAngle: end, clockwise: false)
        path.addArc(center: center, radius: inner, startAngle: end, endAngle: start, clockwise: true)
        path.closeSubpath()
        return path
    }
}
