import XCTest
@testable import KandoNative

final class MenuLayoutTests: XCTestCase {
    private func menuItem(angle: Double? = nil) -> KandoMenuItem {
        var item = KandoMenuItem(type: .button, name: "Item", icon: "circle")
        item.angle = angle
        return item
    }

    func testEvenSpacingUsesKandoBearingConvention() {
        let items = [menuItem(), menuItem(), menuItem()]
        let angles = MenuLayout.itemAngles(for: items)

        XCTAssertEqual(angles.count, 3)
        XCTAssertEqual(angles[0], 0, accuracy: 0.001)
        XCTAssertEqual(angles[1], 120, accuracy: 0.001)
        XCTAssertEqual(angles[2], 240, accuracy: 0.001)
    }

    func testFixedAnglesAreKeptAcrossZeroDegreeWrap() {
        let items = [menuItem(angle: 300), menuItem(angle: 20), menuItem(angle: 80)]
        let angles = MenuLayout.itemAngles(for: items)

        XCTAssertEqual(angles[0], 300, accuracy: 0.001)
        XCTAssertEqual(angles[1], 20, accuracy: 0.001)
        XCTAssertEqual(angles[2], 80, accuracy: 0.001)
    }

    func testWedgesHitTestAcrossZeroDegreeBoundary() {
        let angles = MenuLayout.itemAngles(for: [menuItem(), menuItem(), menuItem(), menuItem()])
        let wedges = MenuLayout.wedges(for: angles)

        XCTAssertEqual(wedges.count, 4)
        XCTAssertTrue(wedges[0].contains(350))
        XCTAssertTrue(wedges[0].contains(0))
        XCTAssertFalse(wedges[0].contains(90))
        XCTAssertEqual(wedges.first(where: { $0.contains(90) })?.index, 1)
    }

    func testParentGapIsNotSelectableAsAChildWedge() {
        let wedges = MenuLayout.wedges(for: [0, 120, 240], parentAngle: 60)
        let first = try! XCTUnwrap(wedges.first)

        XCTAssertTrue(first.contains(0))
        XCTAssertFalse(first.contains(60))
    }

    func testSingleItemRootCoversFullCircle() {
        let wedge = MenuLayout.wedges(for: [45]).first!
        XCTAssertTrue(wedge.contains(45))
        XCTAssertTrue(wedge.contains(225))
        XCTAssertTrue(wedge.contains(350))
    }

    func testSingleItemSubmenuLeavesParentGap() {
        let wedge = MenuLayout.wedges(for: [180], parentAngle: 0).first!
        XCTAssertTrue(wedge.contains(180))
        XCTAssertFalse(wedge.contains(0))
    }
}
