import XCTest
import AppKit
@testable import Slab

final class FlyoutGeometryTests: XCTestCase {
    private let geometry = FlyoutGeometry(layouts: flyoutLayouts)

    func testEmptyFlyoutKeepsOneRowButContainsNoTargets() {
        let empty = FlyoutGeometry(layouts: [])
        XCTAssertEqual(empty.rows, 1)
        XCTAssertEqual(empty.size, CGSize(width: 392, height: 126))
        XCTAssertNil(empty.hit(at: CGPoint(x: 70, y: 75)))
    }

    func testFlyoutHeightIncreasesOnlyWhenAnotherRowIsNeeded() {
        let expected = [1, 1, 1, 1, 2, 2, 2, 3]
        for (count, rows) in expected.enumerated() {
            let geometry = FlyoutGeometry(layouts: Array(builtInLayouts.prefix(count)))
            XCTAssertEqual(geometry.rows, rows, "\(count) cards")
            XCTAssertEqual(geometry.size.height, CGFloat(126 + (rows - 1) * 86))
        }
    }

    func testTwoRowFlyoutHasInsetsAndHeader() {
        XCTAssertEqual(geometry.size, CGSize(width: 392, height: 212))
        XCTAssertEqual(geometry.cardFrame(at: 0), CGRect(x: 10, y: 36, width: 120, height: 80))
        XCTAssertEqual(geometry.cardFrame(at: 2), CGRect(x: 262, y: 36, width: 120, height: 80))
        XCTAssertEqual(geometry.cardFrame(at: 3), CGRect(x: 10, y: 122, width: 120, height: 80))
        XCTAssertEqual(geometry.cardFrame(at: 5), CGRect(x: 262, y: 122, width: 120, height: 80))
    }

    func testGlyphHasEqualPaddingOnAllSides() {
        XCTAssertEqual(geometry.glyphFrame(at: 4), CGRect(x: 142, y: 128, width: 108, height: 68))
    }

    func testQuadrantFramesMapYUpZonesToYDownCard() {
        let fixture = FlyoutGeometry(layouts: [AnyLayoutTemplate(QuadGrid())])
        let zones = fixture.layouts[0].zones
        let expected = [
            CGRect(x: 16, y: 42, width: 54, height: 34), CGRect(x: 70, y: 42, width: 54, height: 34),
            CGRect(x: 16, y: 76, width: 54, height: 34), CGRect(x: 70, y: 76, width: 54, height: 34)
        ]
        XCTAssertEqual(zones.map { fixture.zoneFrame(at: 0, zone: $0) }, expected)
    }

    func testEachRenderedZoneCenterHitsItsOwnLayoutAndZone() throws {
        for (index, layout) in geometry.layouts.enumerated() {
            for zone in layout.zones {
                let rect = geometry.zoneFrame(at: index, zone: zone)
                let hit = try XCTUnwrap(geometry.hit(at: CGPoint(x: rect.midX, y: rect.midY)), "\(layout.id).\(zone.id)")
                XCTAssertEqual(hit.layout.id, layout.id)
                XCTAssertEqual(hit.zone, zone)
            }
        }
    }

    func testDirectHitWinsEvenWhenAnotherZoneCenterIsCloser() throws {
        let fixture = FlyoutGeometry(layouts: [AnyLayoutTemplate(LeftThirtyRightSeventy())])
        // x = 50 is just inside the large right zone, nearer the left zone's center.
        let hit = try XCTUnwrap(fixture.hit(at: CGPoint(x: 50, y: 75)))
        XCTAssertEqual(hit.zone.id, "right")
    }

    func testPaddingAcrossTopAndBottomUsesNearestZoneCenters() throws {
        let fixture = FlyoutGeometry(layouts: [AnyLayoutTemplate(QuadGrid())])
        let corners: [(CGPoint, String)] = [
            (CGPoint(x: 12, y: 38), "topLeft"), (CGPoint(x: 127, y: 38), "topRight"),
            (CGPoint(x: 12, y: 114), "bottomLeft"), (CGPoint(x: 127, y: 114), "bottomRight")
        ]
        for (point, zoneID) in corners {
            let hit = try XCTUnwrap(fixture.hit(at: point))
            XCTAssertEqual(hit.zone.id, zoneID)
        }
    }

    func testDrawnGutterBetweenZonesDoesNotCreateADeadHitRegion() {
        let seam = CGPoint(x: 70, y: 70)
        XCTAssertNotNil(geometry.hit(at: seam))
        XCTAssertEqual(geometry.hit(at: CGPoint(x: 69.75, y: 70))?.zone.id, "left")
        XCTAssertEqual(geometry.hit(at: CGPoint(x: 70.25, y: 70))?.zone.id, "right")
    }

    func testMissesHeaderMarginsGuttersAndOutsidePanel() {
        let misses = [
            CGPoint(x: 70, y: 34), CGPoint(x: 9, y: 60), CGPoint(x: 133, y: 60),
            CGPoint(x: 70, y: 119), CGPoint(x: 70, y: 203), CGPoint(x: -1, y: 0),
            CGPoint(x: 393, y: 80)
        ]
        for point in misses {
            XCTAssertNil(geometry.hit(at: point), "\(point)")
        }
    }

    func testUnoccupiedGridCellIsNotAHitTarget() {
        let partial = FlyoutGeometry(layouts: Array(flyoutLayouts.prefix(4)))
        let cell = partial.cardFrame(at: 4)
        XCTAssertNil(partial.hit(at: CGPoint(x: cell.midX, y: cell.midY)))
    }

    func testCardWithoutZonesCannotBeHit() {
        let empty = CustomLayout(id: "empty", name: "Empty", zones: [])
        let fixture = FlyoutGeometry(layouts: [AnyLayoutTemplate(empty)])
        XCTAssertNil(fixture.hit(at: CGPoint(x: 70, y: 75)))
    }
}

final class GlyphMetricsTests: XCTestCase {
    private let full = CGRect(x: 0, y: 0, width: 1, height: 1)

    func testFrameScalesAxesIndependentlyAndFlipsTopEdge() {
        let unit = CGRect(x: 0.25, y: 0.125, width: 0.5, height: 0.25)
        XCTAssertEqual(LayoutGlyphMetrics.frame(for: unit, in: CGSize(width: 80, height: 48)),
                       CGRect(x: 20, y: 30, width: 40, height: 12))
    }

    func testZeroGapTileMatchesUninsetFrame() {
        let unit = QuadGrid().zones[2].unitRect
        let size = CGSize(width: 90, height: 50)
        XCTAssertEqual(LayoutGlyphMetrics.tile(for: unit, in: size, gap: 0), LayoutGlyphMetrics.frame(for: unit, in: size))
    }

    func testGapIsSplitBetweenAdjacentTiles() {
        let layout = LeftRightHalves()
        let size = CGSize(width: 80, height: 48)
        let left = LayoutGlyphMetrics.tile(for: layout.zones[0].unitRect, in: size, gap: 4)
        let right = LayoutGlyphMetrics.tile(for: layout.zones[1].unitRect, in: size, gap: 4)
        XCTAssertEqual(left, CGRect(x: 2, y: 2, width: 36, height: 44))
        XCTAssertEqual(right, CGRect(x: 42, y: 2, width: 36, height: 44))
        XCTAssertEqual(right.minX - left.maxX, 4)
    }

    func testTilesStayFiniteAndNonnegativeForZeroTinyAndNarrowGlyphs() {
        for size in [CGSize.zero, CGSize(width: 0.02, height: 0.02), CGSize(width: 1, height: 16), CGSize(width: 16, height: 1)] {
            for layout in flyoutLayouts {
                for zone in layout.zones {
                    let tile = LayoutGlyphMetrics.tile(for: zone.unitRect, in: size, gap: 3)
                    XCTAssertFalse(tile.isNull)
                    XCTAssertTrue(tile.origin.x.isFinite && tile.origin.y.isFinite)
                    XCTAssertGreaterThanOrEqual(tile.size.width, 0)
                    XCTAssertGreaterThanOrEqual(tile.size.height, 0)
                }
            }
        }
    }

    func testTileSmallerThanGapCollapsesOnlyTheAffectedAxis() {
        let tile = LayoutGlyphMetrics.tile(for: full, in: CGSize(width: 2, height: 10), gap: 4)
        XCTAssertEqual(tile.size, CGSize(width: 0, height: 6))
    }
}
