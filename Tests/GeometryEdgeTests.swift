import XCTest
import AppKit
@testable import Slab

final class WindowGeometryEdgeTests: XCTestCase {
    private let visible = CGRect(x: -500, y: 60, width: 400, height: 200)

    func testGapLargerThanZoneDoesNotInvertRawDimensions() {
        let zone = CGRect(x: 0, y: 0, width: 0.05, height: 0.1)
        let result = WindowGeometry.frame(unitRect: zone, in: visible, gap: 40)
        XCTAssertEqual(result, CGRect(x: -500, y: 60, width: 20, height: 20))
        XCTAssertEqual(result.size, CGSize(width: 20, height: 20))
    }

    func testOversizedGapCentersMinimumWidthInWideEnoughZone() {
        let zone = CGRect(x: 0, y: 0, width: 0.15, height: 1)
        let result = WindowGeometry.frame(unitRect: zone, in: visible, gap: 40)
        XCTAssertEqual(result, CGRect(x: -490, y: 100, width: 40, height: 120))
    }

    func testNegativeGapIsEquivalentToZero() {
        let zone = CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        XCTAssertEqual(WindowGeometry.frame(unitRect: zone, in: visible, gap: -5),
                       CGRect(x: -400, y: 110, width: 200, height: 100))
    }

    func testGapInsetsTolerateFloatingPointDriftAtAnOuterEdge() {
        let zone = CGRect(x: 0.0005, y: 0.01, width: 0.5, height: 0.9895)
        let insets = WindowGeometry.gapInsets(for: zone, gap: 14)
        XCTAssertEqual(insets.left, 14)
        XCTAssertEqual(insets.top, 14)
        XCTAssertEqual(insets.right, 7)
        XCTAssertEqual(insets.bottom, 7)
    }

    func testInverseTreatsScreenEdgesWithinToleranceAsExact() {
        let snapped = CGRect(x: -489, y: 71, width: 378, height: 178)
        XCTAssertEqual(WindowGeometry.unitRect(ofSnappedFrame: snapped, in: visible, gap: 10),
                       CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    func testInverseReturnsZeroForDegenerateVisibleFrame() {
        XCTAssertEqual(WindowGeometry.unitRect(ofSnappedFrame: visible, in: .zero, gap: 10), .zero)
        XCTAssertEqual(WindowGeometry.unitRect(ofSnappedFrame: visible, in: CGRect(x: 5, y: 5, width: 8, height: 0), gap: 0), .zero)
    }

    func testClampShrinksOversizedAxisAndSlidesOtherAxis() {
        let window = CGRect(x: -570, y: 250, width: 600, height: 70)
        XCTAssertEqual(WindowGeometry.clamp(window, into: visible), CGRect(x: -500, y: 190, width: 400, height: 70))
    }

    func testProportionalFrameFallsBackToClampingForEmptySource() {
        let window = CGRect(x: -250, y: 50, width: 200, height: 120)
        XCTAssertEqual(WindowGeometry.proportionalFrame(window, from: .zero, to: visible),
                       CGRect(x: -300, y: 60, width: 200, height: 120))
    }

    func testCenteredShrinksOnlyTheOversizedAxis() {
        XCTAssertEqual(WindowGeometry.centered(size: CGSize(width: 480, height: 80), in: visible),
                       CGRect(x: -500, y: 120, width: 400, height: 80))
    }

    func testCenteredUsesBoundsOrigin() {
        XCTAssertEqual(WindowGeometry.centered(size: CGSize(width: 100, height: 50), in: visible),
                       CGRect(x: -350, y: 135, width: 100, height: 50))
    }

    func testApproximateEqualityIncludesToleranceOnAllFourComponents() {
        let other = CGRect(x: -502, y: 62, width: 402, height: 198)
        XCTAssertTrue(WindowGeometry.approximatelyEqual(visible, other))
        XCTAssertFalse(WindowGeometry.approximatelyEqual(visible, other, tolerance: 1.99))
    }

    func testApproximateEqualityChecksSizeEvenAtIdenticalOrigin() {
        let taller = CGRect(origin: visible.origin, size: CGSize(width: visible.width, height: visible.height + 3))
        XCTAssertFalse(WindowGeometry.approximatelyEqual(visible, taller))
    }

    func testRestoreDragClampsGrabBeyondRightEdgeAndBelowRestoredFrame() {
        let down = CGRect(x: 40, y: 30, width: 200, height: 100)
        let frame = WindowGeometry.restoredDragFrame(restoredSize: CGSize(width: 70, height: 20), downFrame: down,
                                                     grab: CGPoint(x: 250, y: 60), cursor: CGPoint(x: 300, y: 70))
        XCTAssertEqual(frame, CGRect(x: 230, y: 51, width: 70, height: 20))
    }

    func testRestoreDragClampsGrabAboveAndLeftOfWindow() {
        let frame = WindowGeometry.restoredDragFrame(restoredSize: CGSize(width: 70, height: 20), downFrame: visible,
                                                     grab: CGPoint(x: -510, y: 50), cursor: CGPoint(x: 40, y: 65))
        XCTAssertEqual(frame, CGRect(x: 40, y: 65, width: 70, height: 20))
    }

    func testPreviousDisplayWrapsAcrossMultipleTurns() {
        XCTAssertEqual(WindowGeometry.display(after: 40, offset: -7, in: [90, 40, 20]), 90)
    }

    func testDisplayNavigationHandlesEmptyAndSingleDisplayOrders() {
        XCTAssertNil(WindowGeometry.display(after: 40, offset: 1, in: []))
        XCTAssertEqual(WindowGeometry.display(after: 40, offset: -15, in: [40]), 40)
    }

    func testDisplayOrderBreaksIdenticalFrameTiesByInputIndex() {
        let right = visible.offsetBy(dx: 400, dy: 0)
        XCTAssertEqual(WindowGeometry.displayOrder(of: [right, visible, right, visible]), [1, 3, 0, 2])
    }
}

final class ScreenCoordinateTests: XCTestCase {
    func testPointOnDisplayAbovePrimaryHasNegativeQuartzY() {
        let point = CGPoint(x: -160, y: 1350)
        let quartz = ScreenManager.toQuartz(point, primaryHeight: 1000)
        XCTAssertEqual(quartz, CGPoint(x: -160, y: -350))
        XCTAssertEqual(ScreenManager.toAppKit(quartz, primaryHeight: 1000), point)
    }

    func testRectBelowPrimaryUsesItsTopEdgeForQuartzOrigin() {
        let appKit = CGRect(x: 1220, y: -450, width: 160, height: 300)
        let quartz = CGRect(x: 1220, y: 1150, width: 160, height: 300)
        XCTAssertEqual(ScreenManager.toQuartz(appKit, primaryHeight: 1000), quartz)
        XCTAssertEqual(ScreenManager.toAppKit(quartz, primaryHeight: 1000), appKit)
    }

    func testRectOriginMatchesConversionOfAppKitTopLeftPoint() {
        let rect = CGRect(x: -100, y: 280, width: 80, height: 90)
        let topLeft = CGPoint(x: rect.minX, y: rect.maxY)
        XCTAssertEqual(ScreenManager.toQuartz(rect, primaryHeight: 800).origin,
                       ScreenManager.toQuartz(topLeft, primaryHeight: 800))
    }
}

final class SnapStateEdgeTests: XCTestCase {
    private let frame = CGRect(x: 20, y: 40, width: 480, height: 320)
    private let time = Date(timeIntervalSinceReferenceDate: 2000)

    private func recordedCycle() -> SnapCycleTracker {
        var tracker = SnapCycleTracker()
        tracker.didSnap(edge: .right, windowID: 11, pid: 22, frame: frame, step: 0, now: time)
        return tracker
    }

    func testCycleResetsIfPIDChangesForReusedWindowID() {
        XCTAssertEqual(recordedCycle().step(for: .right, windowID: 11, pid: 23, currentFrame: frame, now: time), 0)
    }

    func testCycleAtExactTimeoutStillAdvances() {
        XCTAssertEqual(recordedCycle().step(for: .right, windowID: 11, pid: 22, currentFrame: frame,
                                            now: time + SnapCycleTracker.timeout), 1)
    }

    func testCycleRejectsClockMovingBackward() {
        XCTAssertEqual(recordedCycle().step(for: .right, windowID: 11, pid: 22, currentFrame: frame, now: time - 0.5), 0)
    }

    func testCycleAcceptsSmallPositionAndSizeDrift() {
        let drifted = CGRect(x: 22, y: 38, width: 482, height: 318)
        XCTAssertEqual(recordedCycle().step(for: .right, windowID: 11, pid: 22, currentFrame: drifted, now: time), 1)
    }

    func testCycleRegionsWrapNegativeAndLargePositiveSteps() {
        for edge in [CycleEdge.left, .right, .top, .bottom] {
            let expected = SnapCycleTracker.unitRect(for: edge, step: 2)
            XCTAssertEqual(SnapCycleTracker.unitRect(for: edge, step: -1), expected)
            XCTAssertEqual(SnapCycleTracker.unitRect(for: edge, step: 302), expected)
        }
    }

    func testHistorySettingOriginalPreservesSnapRecord() {
        let history = WindowHistory()
        let unit = CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        history.markSnapped(windowID: 10, frame: frame, unitRect: unit)
        history.record(windowID: 10, frame: .zero)
        history.setOriginal(frame.offsetBy(dx: 400, dy: 0), for: 10)
        XCTAssertEqual(history.original(for: 10), frame.offsetBy(dx: 400, dy: 0))
        XCTAssertEqual(history.snapRecord(for: 10), WindowHistory.SnapRecord(frame: frame, unitRect: unit))
    }

    func testHistoryReplacesPreviousSnapRecordIncludingOptionalRegion() {
        let history = WindowHistory()
        history.markSnapped(windowID: 10, frame: .zero, unitRect: CGRect(x: 0, y: 0, width: 1, height: 1))
        history.markSnapped(windowID: 10, frame: frame, unitRect: nil)
        XCTAssertEqual(history.snapRecord(for: 10), WindowHistory.SnapRecord(frame: frame, unitRect: nil))
    }

    func testHistoryClearDropsBothRecordsForOnlyOneWindow() {
        let history = WindowHistory()
        for id in [CGWindowID(10), 11] {
            history.record(windowID: id, frame: frame)
            history.markSnapped(windowID: id, frame: frame, unitRect: nil)
        }
        history.clear(windowID: 10)
        XCTAssertNil(history.original(for: 10))
        XCTAssertNil(history.snapRecord(for: 10))
        XCTAssertEqual(history.original(for: 11), frame)
        XCTAssertNotNil(history.snapRecord(for: 11))
    }

    func testHistoryPrunesSnapRecordsEvenWithoutSavedOriginals() {
        let history = WindowHistory()
        history.markSnapped(windowID: 10, frame: frame, unitRect: nil)
        history.markSnapped(windowID: 11, frame: frame, unitRect: nil)
        history.pruneStale(against: [11])
        XCTAssertNil(history.snapRecord(for: 10))
        XCTAssertNotNil(history.snapRecord(for: 11))
    }

    func testHistoryDriftUsesRadialDistanceAndDoesNotRelaxSizeTolerance() {
        let history = WindowHistory()
        history.markSnapped(windowID: 10, frame: frame, unitRect: nil)
        let shifted = frame.offsetBy(dx: 3, dy: 4)
        XCTAssertTrue(history.isSnapped(windowID: 10, currentFrame: shifted, cursorDrift: 3))
        XCTAssertFalse(history.isSnapped(windowID: 10, currentFrame: shifted, cursorDrift: 2))
        let wider = CGRect(origin: frame.origin, size: CGSize(width: frame.width + 3, height: frame.height))
        XCTAssertFalse(history.isSnapped(windowID: 10, currentFrame: wider, cursorDrift: 40))
    }
}
