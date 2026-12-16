import XCTest
import AppKit
@testable import Slab

final class EditorMagnetTests: XCTestCase {
    func testSnapChoosesNearestTargetEvenWhenItAppearsLater() {
        XCTAssertEqual(Magnets.snap(0.47, to: [0.40, 0.52, 0.5], threshold: 0.08), 0.5)
    }

    func testSnapReturnsOriginalValueForEmptyOrDistantTargets() {
        XCTAssertEqual(Magnets.snap(0.4, to: [], threshold: 0.1), 0.4)
        XCTAssertEqual(Magnets.snap(0.4, to: [0, 1], threshold: 0.1), 0.4)
    }

    func testSnapRequiresDistanceStrictlyInsideThreshold() {
        XCTAssertEqual(Magnets.snap(0.375, to: [0.5], threshold: 0.125), 0.375)
        XCTAssertEqual(Magnets.snap(0.375, to: [0.5], threshold: 0.126), 0.5)
    }

    func testSnapKeepsFirstTargetWhenDistancesTie() {
        XCTAssertEqual(Magnets.snap(0.5, to: [0.625, 0.375], threshold: 0.25), 0.625)
    }

    func testOffsetCanSnapOnlyTheLeadingEdge() {
        XCTAssertEqual(Magnets.offset(lo: 0.28125, hi: 0.625, targets: [0.25], threshold: 0.0625), -0.03125)
    }

    func testOffsetCanSnapOnlyTheTrailingEdge() {
        XCTAssertEqual(Magnets.offset(lo: 0.3125, hi: 0.71875, targets: [0.75], threshold: 0.0625), 0.03125)
    }

    func testOffsetPicksCloserOfTwoCandidateEdges() {
        XCTAssertEqual(Magnets.offset(lo: 0.28125, hi: 0.734375, targets: [0.25, 0.75], threshold: 0.0625), 0.015625)
    }

    func testOffsetChoosesLeadingEdgeWhenBothEdgesAreEquallyClose() {
        XCTAssertEqual(Magnets.offset(lo: 0.28125, hi: 0.71875, targets: [0.25, 0.75], threshold: 0.0625), -0.03125)
    }

    func testOffsetIsZeroWhenNeitherEdgeMatches() {
        XCTAssertEqual(Magnets.offset(lo: 0.375, hi: 0.625, targets: [0.25, 0.75], threshold: 0.0625), 0)
    }

    func testOffsetKeepsAnAlreadyAlignedEdgeInPlace() {
        XCTAssertEqual(Magnets.offset(lo: 0.25, hi: 0.71875, targets: [0.25, 0.75], threshold: 0.0625), 0)
        XCTAssertEqual(Magnets.offset(lo: 0.28125, hi: 0.75, targets: [0.25, 0.75], threshold: 0.0625), 0)
    }
}

final class EditableZoneModelTests: XCTestCase {
    private let id = UUID(uuid: (1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2))

    func testSavedUUIDLabelAndGeometryRoundTrip() {
        let zone = LayoutZone(id: id.uuidString, label: "Notes", unitRect: CGRect(x: 0.125, y: 0.375, width: 0.5, height: 0.25))
        let editable = EditableZone(from: zone)
        XCTAssertEqual(editable.id, id)
        XCTAssertEqual(editable.toLayoutZone(), zone)
    }

    func testLegacyIDConvertsToUUIDWithoutLosingGeometryOrLabel() {
        let zone = LeftRightHalves().zones[0]
        let converted = EditableZone(from: zone).toLayoutZone()
        XCTAssertNotNil(UUID(uuidString: converted.id))
        XCTAssertEqual(converted.label, zone.label)
        XCTAssertEqual(converted.unitRect, zone.unitRect)
    }

    func testUnitTopMeasuresDistanceFromScreenTopToZoneTop() {
        let zone = EditableZone(id: id, label: "Notes", unitRect: CGRect(x: 0.125, y: 0.5, width: 0.5, height: 0.375))
        XCTAssertEqual(zone.unitTop, 0.125)
    }

    func testSettingUnitTopConvertsBackToYUpWithoutChangingSize() {
        var zone = EditableZone(id: id, label: "Notes", unitRect: CGRect(x: 0.125, y: 0.5, width: 0.5, height: 0.375))
        zone.unitTop = 0.25
        XCTAssertEqual(zone.unitRect, CGRect(x: 0.125, y: 0.375, width: 0.5, height: 0.375))
    }

    func testTopPositionClampsAtTopAndBottomEdges() {
        var zone = EditableZone(id: id, label: "Notes", unitRect: CGRect(x: 0, y: 0.25, width: 0.5, height: 0.5))
        zone.unitTop = -0.1
        XCTAssertEqual(zone.unitRect.maxY, 1)
        zone.unitTop = 1.1
        XCTAssertEqual(zone.unitRect.minY, 0)
        XCTAssertEqual(zone.unitTop, 0.5)
    }

    func testLeftPositionCannotMoveZonePastRightEdge() {
        var zone = EditableZone(id: id, label: "Notes", unitRect: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
        zone.unitX = -0.1
        XCTAssertEqual(zone.unitX, 0)
        zone.unitX = 0.9
        XCTAssertEqual(zone.unitX, 0.5)
        XCTAssertEqual(zone.unitRect.maxX, 1)
    }

    func testSizeInputsHaveFivePercentMinimum() {
        var zone = EditableZone(id: id, label: "Notes", unitRect: CGRect(x: 0, y: 0, width: 0.5, height: 0.5))
        zone.unitW = 0
        zone.unitH = -0.25
        XCTAssertEqual(zone.unitW, 0.05)
        XCTAssertEqual(zone.unitH, 0.05)
    }

    func testWidthAndHeightCannotExpandBeyondRightAndTopEdges() {
        var zone = EditableZone(id: id, label: "Notes", unitRect: CGRect(x: 0.25, y: 0.375, width: 0.5, height: 0.5))
        zone.unitW = 1
        zone.unitH = 1
        XCTAssertEqual(zone.unitRect, CGRect(x: 0.25, y: 0.375, width: 0.75, height: 0.625))
    }

    func testSizeDescriptionRoundsEachAxisIndependently() {
        let zone = EditableZone(id: id, label: "Notes", unitRect: CGRect(x: 0, y: 0, width: 1 / 3, height: 0.666))
        XCTAssertEqual(zone.sizeDescription, "33 × 67%")
    }
}
