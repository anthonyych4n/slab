import XCTest
import AppKit
@testable import Slab

final class HotkeyPresentationTests: XCTestCase {
    func testEveryPresentedShortcutGroupHasATitleAndActions() {
        for group in HotkeyGroup.allCases {
            XCTAssertFalse(group.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertTrue(HotkeyAction.allCases.contains { $0.group == group }, group.rawValue)
        }
    }

    func testEveryActionCanRenderItsRegionOrSymbol() {
        for action in HotkeyAction.allCases {
            XCTAssertTrue(HotkeyGroup.allCases.contains(action.group), action.rawValue)
            XCTAssertFalse(action.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, action.rawValue)
            if let rect = action.regionUnitRect {
                XCTAssertGreaterThan(rect.size.width, 0, action.rawValue)
                XCTAssertGreaterThan(rect.size.height, 0, action.rawValue)
                XCTAssertGreaterThanOrEqual(rect.minX, 0, action.rawValue)
                XCTAssertGreaterThanOrEqual(rect.minY, 0, action.rawValue)
                XCTAssertLessThanOrEqual(rect.maxX, 1, action.rawValue)
                XCTAssertLessThanOrEqual(rect.maxY, 1, action.rawValue)
            } else {
                XCTAssertNotNil(NSImage(systemSymbolName: action.symbolName, accessibilityDescription: action.displayName),
                                "\(action.rawValue): \(action.symbolName)")
            }
        }
    }

    func testQuarterHotkeysMatchTheCorrespondingLayoutZones() {
        let actions: [HotkeyAction] = [.snapTopLeft, .snapTopRight, .snapBotLeft, .snapBotRight]
        XCTAssertEqual(actions.compactMap(\.regionUnitRect), QuadGrid().zones.map(\.unitRect))
    }

    func testAlmostMaximizeRegionIsNinetyPercentAndCentered() throws {
        let region = try XCTUnwrap(HotkeyAction.almostMaximize.regionUnitRect)
        XCTAssertEqual(region.size, CGSize(width: 0.9, height: 0.9))
        XCTAssertEqual(region.midX, 0.5, accuracy: 1e-9)
        XCTAssertEqual(region.midY, 0.5, accuracy: 1e-9)
    }
}
