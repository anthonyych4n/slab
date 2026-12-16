import XCTest
import AppKit
@testable import Slab

final class BuiltInLayoutModelTests: XCTestCase {
    func testCanonicalLayoutsHaveUniqueIDs() {
        XCTAssertFalse(builtInLayouts.isEmpty)
        XCTAssertEqual(Set(builtInLayouts.map(\.id)).count, builtInLayouts.count)
        for layout in builtInLayouts {
            XCTAssertFalse(layout.id.isEmpty)
            XCTAssertFalse(layout.name.isEmpty, layout.id)
        }
    }

    func testFlyoutLayoutsAreDistinctCanonicalLayouts() throws {
        XCTAssertFalse(flyoutLayouts.isEmpty)
        XCTAssertEqual(Set(flyoutLayouts.map(\.id)).count, flyoutLayouts.count)
        for layout in flyoutLayouts {
            let canonical = try XCTUnwrap(builtInLayouts.first { $0.id == layout.id })
            XCTAssertEqual(layout.zones, canonical.zones, layout.id)
        }
    }

    func testEveryLayoutContainsLabeledZonesWithUniqueIDs() {
        for layout in builtInLayouts {
            XCTAssertFalse(layout.zones.isEmpty, layout.id)
            XCTAssertEqual(Set(layout.zones.map(\.id)).count, layout.zones.count, layout.id)
            for zone in layout.zones {
                XCTAssertFalse(zone.id.isEmpty, layout.id)
                XCTAssertFalse(zone.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, layout.id)
            }
        }
    }

    func testEveryZoneHasPositiveDimensionsAndFitsInTheUnitSquare() {
        for layout in builtInLayouts {
            for zone in layout.zones {
                let rect = zone.unitRect
                let context = "\(layout.id).\(zone.id)"
                XCTAssertGreaterThan(rect.size.width, 0, context)
                XCTAssertGreaterThan(rect.size.height, 0, context)
                XCTAssertGreaterThanOrEqual(rect.minX, 0, context)
                XCTAssertGreaterThanOrEqual(rect.minY, 0, context)
                XCTAssertLessThanOrEqual(rect.maxX, 1 + 1e-9, context)
                XCTAssertLessThanOrEqual(rect.maxY, 1 + 1e-9, context)
            }
        }
    }

    func testNoPairOfBuiltInZonesOverlaps() {
        for layout in builtInLayouts {
            for (index, zone) in layout.zones.enumerated() {
                for other in layout.zones.dropFirst(index + 1) {
                    let overlap = zone.unitRect.intersection(other.unitRect)
                    XCTAssertTrue(overlap.isNull || overlap.width * overlap.height < 1e-9, "\(layout.id).\(zone.id) and \(other.id)")
                }
            }
        }
    }

    func testEveryBuiltInTilesTheUnitSquare() {
        for layout in builtInLayouts {
            let area = layout.zones.reduce(CGFloat.zero) { $0 + $1.unitRect.width * $1.unitRect.height }
            XCTAssertEqual(area, 1, accuracy: 1e-9, layout.id)
        }
    }

    func testTypeErasurePreservesLayoutMetadataAndZoneOrder() {
        let original = MainLeftTwoRight()
        let wrapped = AnyLayoutTemplate(original)
        XCTAssertEqual(wrapped.id, original.id)
        XCTAssertEqual(wrapped.name, original.name)
        XCTAssertEqual(wrapped.icon, original.icon)
        XCTAssertEqual(wrapped.zones, original.zones)
    }
}

final class LayoutCodingTests: XCTestCase {
    private let zone = LayoutZone(id: "notes", label: "Notes", unitRect: CGRect(x: 0.125, y: 0.25, width: 0.375, height: 0.5))

    func testZoneEncodesExistingFlatStorageKeys() throws {
        let data = try JSONEncoder().encode(zone)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["id", "label", "unitX", "unitY", "unitW", "unitH"])
        XCTAssertEqual(fields["unitX"] as? Double, 0.125)
        XCTAssertEqual(fields["unitY"] as? Double, 0.25)
        XCTAssertEqual(fields["unitW"] as? Double, 0.375)
        XCTAssertEqual(fields["unitH"] as? Double, 0.5)
    }

    func testDecodesExistingCustomLayoutFormat() throws {
        let json = """
        {"id":"work","name":"Work","icon":"rectangle.dashed","zones":[
          {"id":"notes","label":"Notes","unitX":0.125,"unitY":0.25,"unitW":0.375,"unitH":0.5}
        ]}
        """
        let layout = try JSONDecoder().decode(CustomLayout.self, from: Data(json.utf8))
        XCTAssertEqual(layout.id, "work")
        XCTAssertEqual(layout.name, "Work")
        XCTAssertEqual(layout.icon, "rectangle.dashed")
        XCTAssertEqual(layout.zones, [zone])
    }

    func testZoneRejectsMissingHeight() {
        let json = """
        {"id":"notes","label":"Notes","unitX":0,"unitY":0,"unitW":1}
        """
        XCTAssertThrowsError(try JSONDecoder().decode(LayoutZone.self, from: Data(json.utf8)))
    }

    func testAllBuiltInZoneArraysRoundTripThroughJSON() throws {
        for layout in builtInLayouts {
            let encoded = try JSONEncoder().encode(layout.zones)
            XCTAssertEqual(try JSONDecoder().decode([LayoutZone].self, from: encoded), layout.zones, layout.id)
        }
    }

    func testCustomLayoutRoundTripPreservesZoneOrderAndMetadata() throws {
        let original = CustomLayout(id: "work", name: "Écriture", icon: "sidebar.right", zones: [zone] + LeftRightHalves().zones)
        let decoded = try JSONDecoder().decode(CustomLayout.self, from: JSONEncoder().encode(original))
        XCTAssertEqual(decoded.id, original.id)
        XCTAssertEqual(decoded.name, original.name)
        XCTAssertEqual(decoded.icon, original.icon)
        XCTAssertEqual(decoded.zones, original.zones)
    }

    func testRoundTrippedZoneCanLookUpOriginalHashableKey() throws {
        let decoded = try JSONDecoder().decode(LayoutZone.self, from: JSONEncoder().encode(zone))
        let zoneSet: Set<LayoutZone> = [zone]
        XCTAssertTrue(zoneSet.contains(decoded))
    }
}

final class SyntheticLayoutFrameTests: XCTestCase {
    private let visible = CGRect(x: -1200, y: 200, width: 1200, height: 800)

    func testGapAtOuterEdgesAndSharedSeamOnOffsetDisplay() {
        let layout = LeftRightHalves()
        let left = layout.appKitFrame(for: layout.zones[0], in: visible, gap: 12)
        let right = layout.appKitFrame(for: layout.zones[1], in: visible, gap: 12)
        XCTAssertEqual(left, CGRect(x: -1188, y: 212, width: 582, height: 776))
        XCTAssertEqual(right, CGRect(x: -594, y: 212, width: 582, height: 776))
        XCTAssertEqual(right.minX - left.maxX, 12)
    }

    func testQuartzFramesFlipVerticalSeamAroundPrimaryDisplayHeight() {
        let layout = AnyLayoutTemplate(TopBottomHalves())
        let top = layout.quartzFrame(for: layout.zones[0], in: visible, primaryScreenHeight: 900, gap: 12)
        let bottom = layout.quartzFrame(for: layout.zones[1], in: visible, primaryScreenHeight: 900, gap: 12)
        XCTAssertEqual(top, CGRect(x: -1188, y: -88, width: 1176, height: 382))
        XCTAssertEqual(bottom, CGRect(x: -1188, y: 306, width: 1176, height: 382))
        XCTAssertEqual(bottom.minY - top.maxY, 12)
    }

    func testFullScreenWithGapUsesEveryVisibleEdge() {
        let layout = AnyLayoutTemplate(FullScreenLayout())
        XCTAssertEqual(layout.appKitFrame(for: layout.zones[0], in: visible, gap: 16), visible.insetBy(dx: 16, dy: 16))
    }

    func testInteriorCustomZoneGetsHalfGapOnEachSide() {
        let zone = LayoutZone(id: "inset", label: "Inset", unitRect: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
        let layout = CustomLayout(id: "custom", name: "Custom", zones: [zone])
        XCTAssertEqual(layout.appKitFrame(for: zone, in: visible, gap: 10), CGRect(x: -895, y: 405, width: 590, height: 390))
    }
}
