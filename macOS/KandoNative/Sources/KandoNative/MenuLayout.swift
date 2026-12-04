import Foundation

struct MenuWedge: Identifiable {
    let index: Int
    let center: Double
    let start: Double
    let end: Double

    var id: Int { index }

    func contains(_ inputAngle: Double) -> Bool {
        var angle = inputAngle.truncatingRemainder(dividingBy: 360)
        while angle < start { angle += 360 }
        while angle > end { angle -= 360 }
        return angle >= start && angle <= end
    }
}

/// Calculates item bearings and wedge bounds in Kando's convention:
/// 0° is up, 90° is right, 180° is down, and 270° is left.
enum MenuLayout {
    static func itemAngles(for items: [KandoMenuItem], parentAngle: Double? = nil) -> [Double] {
        let itemCount = items.count
        guard itemCount > 0 else { return [] }

        var fixedAngles: [(angle: Double, index: Int)] = []
        for (index, item) in items.enumerated() {
            if let angle = item.angle, angle >= 0, angle.isFinite {
                fixedAngles.append((angle.truncatingRemainder(dividingBy: 360), index))
            }
        }

        if let parentAngle {
            for index in fixedAngles.indices where abs(fixedAngles[index].angle - parentAngle) < 0.0001 {
                fixedAngles[index].angle += 0.1
            }
        }

        // Fixed-angle entries must progress monotonically in menu order.
        if fixedAngles.count > 1 {
            for index in 1..<fixedAngles.count {
                let previous = fixedAngles[index - 1].angle
                let current = fixedAngles[index].angle
                if current <= previous {
                    let turns = floor((previous - current) / 360) + 1
                    fixedAngles[index].angle = current + turns * 360
                }
            }
        }

        if let first = fixedAngles.first?.angle {
            fixedAngles.removeAll { $0.angle >= first + 360 }
        }

        if fixedAngles.isEmpty {
            var firstAngle = 0.0
            if let parentAngle {
                let gap = 360.0 / Double(itemCount + 1)
                firstAngle = (0..<itemCount)
                    .map { (parentAngle + Double($0 + 1) * gap).truncatingRemainder(dividingBy: 360) }
                    .min() ?? 0
            }
            fixedAngles = [(firstAngle, 0)]
        }

        var result = Array(repeating: 0.0, count: itemCount)

        for fixedIndex in fixedAngles.indices {
            let nextFixedIndex = (fixedIndex + 1) % fixedAngles.count
            let wedgeBeginIndex = fixedAngles[fixedIndex].index
            let wedgeEndIndex = fixedAngles[nextFixedIndex].index
            let wedgeBeginAngle = fixedAngles[fixedIndex].angle
            var wedgeEndAngle = fixedAngles[nextFixedIndex].angle
            if wedgeEndAngle <= wedgeBeginAngle { wedgeEndAngle += 360 }

            var wedgeItemCount = (wedgeEndIndex - wedgeBeginIndex - 1 + itemCount) % itemCount
            var parentInWedge = false
            var unwrappedParentAngle = parentAngle
            if let parentAngle {
                if parentAngle < wedgeBeginAngle { unwrappedParentAngle = parentAngle + 360 }
                if let unwrappedParentAngle {
                    parentInWedge = unwrappedParentAngle > wedgeBeginAngle && unwrappedParentAngle < wedgeEndAngle
                    if parentInWedge { wedgeItemCount += 1 }
                }
            }

            result[wedgeBeginIndex] = wedgeBeginAngle.truncatingRemainder(dividingBy: 360)
            let itemGap = (wedgeEndAngle - wedgeBeginAngle) / Double(wedgeItemCount + 1)
            var index = (wedgeBeginIndex + 1) % itemCount
            var count = 1
            var parentGapRequired = parentInWedge

            while index != wedgeEndIndex {
                var itemAngle = wedgeBeginAngle + itemGap * Double(count)
                if parentGapRequired,
                   let unwrappedParentAngle,
                   itemAngle + itemGap / 2 - unwrappedParentAngle > 0 {
                    count += 1
                    itemAngle = wedgeBeginAngle + itemGap * Double(count)
                    parentGapRequired = false
                }
                result[index] = itemAngle.truncatingRemainder(dividingBy: 360)
                index = (index + 1) % itemCount
                count += 1
            }
        }

        return result
    }

    static func wedges(for angles: [Double], parentAngle: Double? = nil) -> [MenuWedge] {
        let count = angles.count
        guard count > 0 else { return [] }

        if count == 1 {
            let center = angles[0]
            if let parentAngle {
                var parent = parentAngle
                while parent >= center { parent -= 360 }
                let unwrappedCenter = center <= parent ? center + 360 : center
                let start = (parent + unwrappedCenter) / 2
                let end = (unwrappedCenter + parent + 360) / 2
                return [MenuWedge(index: 0, center: center, start: start, end: end)]
            }
            return [MenuWedge(index: 0, center: center, start: center - 180, end: center + 180)]
        }

        return angles.indices.map { index in
            let center = angles[index]
            var previous = angles[(index + count - 1) % count]
            var next = angles[(index + 1) % count]

            while previous >= center { previous -= 360 }
            while next <= center { next += 360 }

            var start = previous
            var end = next

            if let parentAngle {
                var parent = parentAngle
                while parent <= previous { parent += 360 }
                while parent > previous + 360 { parent -= 360 }
                if parent > previous && parent < center {
                    start = parent
                } else if parent > center && parent < next {
                    end = parent
                }
            }

            // Kando narrows each wedge to half the angular gap around its item center.
            start = center - (center - start) * 0.5
            end = center + (end - center) * 0.5
            return MenuWedge(index: index, center: center, start: start, end: end)
        }
    }
}
