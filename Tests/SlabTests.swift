import XCTest
import AppKit
@testable import Slab

final class LayoutTests: XCTestCase {
    private let visibleFrame = CGRect(x: -1512, y: 26, width: 1512, height: 900)

    func testZoneFrameCoversFullScreen() {
        let layout = FullScreenLayout()
        let zone = layout.zones[0]
        let frame = layout.appKitFrame(for: zone, in: visibleFrame, gap: 0)
        assertRectEqual(frame, visibleFrame, accuracy: 1.0)
    }

    func testLeftRightHalvesFillScreen() {
        let layout = LeftRightHalves()
        let leftFrame  = layout.appKitFrame(for: layout.zones[0], in: visibleFrame, gap: 0)
        let rightFrame = layout.appKitFrame(for: layout.zones[1], in: visibleFrame, gap: 0)
        let combined = leftFrame.union(rightFrame)
        XCTAssertEqual(combined.width,  visibleFrame.width,  accuracy: 1.0)
        XCTAssertEqual(combined.height, visibleFrame.height, accuracy: 1.0)
    }

    func testThreeColumnsFillScreen() {
        let layout = ThreeColumns()
        let totalWidth = layout.zones.reduce(0.0) { $0 + layout.appKitFrame(for: $1, in: visibleFrame, gap: 0).width }
        XCTAssertEqual(totalWidth, visibleFrame.width, accuracy: 1.0)
    }

    func testScreenManagerQuartzRoundtrip() {
        let rect = CGRect(x: 100, y: 200, width: 800, height: 600)
        let quartz  = ScreenManager.toQuartz(rect, primaryHeight: 1080)
        let appKit  = ScreenManager.toAppKit(quartz, primaryHeight: 1080)
        XCTAssertEqual(appKit.origin.x, rect.origin.x, accuracy: 0.1)
        XCTAssertEqual(appKit.origin.y, rect.origin.y, accuracy: 0.1)
        XCTAssertEqual(appKit.width,    rect.width,     accuracy: 0.1)
        XCTAssertEqual(appKit.height,   rect.height,    accuracy: 0.1)
    }

    func testWindowHistoryPreservesFirstFrame() {
        let history = WindowHistory()
        let original = CGRect(x: 0, y: 0, width: 800, height: 600)
        let second   = CGRect(x: 100, y: 100, width: 400, height: 300)
        history.record(windowID: 1, frame: original)
        history.record(windowID: 1, frame: second)  // should be ignored
        XCTAssertEqual(history.original(for: 1), original)
    }

    func testWindowHistoryPrunesStale() {
        let history = WindowHistory()
        history.record(windowID: 1, frame: .zero)
        history.record(windowID: 2, frame: .zero)
        history.pruneStale(against: [2])
        XCTAssertNil(history.original(for: 1))
        XCTAssertNotNil(history.original(for: 2))
    }
}

// MARK: - Repeat-to-cycle

final class SnapCycleTests: XCTestCase {

    private let frame = CGRect(x: 0, y: 25, width: 720, height: 875)
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000)

    func testFirstPressIsHalf() {
        let tracker = SnapCycleTracker()
        XCTAssertEqual(tracker.step(for: .left, windowID: 1, pid: 10, currentFrame: frame, now: t0), 0)
    }

    func testRepeatCyclesHalfThirdTwoThirdsAndWraps() {
        var tracker = SnapCycleTracker()
        var now = t0
        var steps: [Int] = []
        for _ in 0..<4 {
            let step = tracker.step(for: .left, windowID: 1, pid: 10, currentFrame: frame, now: now)
            steps.append(step)
            tracker.didSnap(edge: .left, windowID: 1, pid: 10, frame: frame, step: step, now: now)
            now += 0.5
        }
        XCTAssertEqual(steps, [0, 1, 2, 0])
    }

    func testResetsOnDifferentEdge() {
        var tracker = SnapCycleTracker()
        tracker.didSnap(edge: .left, windowID: 1, pid: 10, frame: frame, step: 0, now: t0)
        XCTAssertEqual(tracker.step(for: .right, windowID: 1, pid: 10, currentFrame: frame, now: t0 + 0.5), 0)
    }

    func testResetsAfterTimeout() {
        var tracker = SnapCycleTracker()
        tracker.didSnap(edge: .left, windowID: 1, pid: 10, frame: frame, step: 0, now: t0)
        XCTAssertEqual(tracker.step(for: .left, windowID: 1, pid: 10, currentFrame: frame, now: t0 + 2.5), 0)
        XCTAssertEqual(tracker.step(for: .left, windowID: 1, pid: 10, currentFrame: frame, now: t0 + 1.9), 1)
    }

    func testResetsWhenWindowMovedInBetween() {
        var tracker = SnapCycleTracker()
        tracker.didSnap(edge: .left, windowID: 1, pid: 10, frame: frame, step: 0, now: t0)
        let moved = frame.offsetBy(dx: 40, dy: 0)
        XCTAssertEqual(tracker.step(for: .left, windowID: 1, pid: 10, currentFrame: moved, now: t0 + 0.5), 0)
    }

    func testResetsForOtherWindowAndWhenDisabledOrReset() {
        var tracker = SnapCycleTracker()
        tracker.didSnap(edge: .left, windowID: 1, pid: 10, frame: frame, step: 0, now: t0)
        XCTAssertEqual(tracker.step(for: .left, windowID: 2, pid: 10, currentFrame: frame, now: t0 + 0.5), 0)
        XCTAssertEqual(tracker.step(for: .left, windowID: 1, pid: 10, currentFrame: frame, now: t0 + 0.5, enabled: false), 0)
        tracker.reset()
        XCTAssertEqual(tracker.step(for: .left, windowID: 1, pid: 10, currentFrame: frame, now: t0 + 0.5), 0)
    }

    func testCycleUnitRects() {
        let third: CGFloat = 1.0 / 3
        assertRectEqual(SnapCycleTracker.unitRect(for: .left, step: 0), CGRect(x: 0, y: 0, width: 0.5, height: 1), accuracy: 1e-9)
        assertRectEqual(SnapCycleTracker.unitRect(for: .left, step: 1), CGRect(x: 0, y: 0, width: third, height: 1), accuracy: 1e-9)
        assertRectEqual(SnapCycleTracker.unitRect(for: .right, step: 2), CGRect(x: third, y: 0, width: 2 * third, height: 1), accuracy: 1e-9)
        // Y-up: top is the high end.
        assertRectEqual(SnapCycleTracker.unitRect(for: .top, step: 1), CGRect(x: 0, y: 2 * third, width: 1, height: third), accuracy: 1e-9)
        assertRectEqual(SnapCycleTracker.unitRect(for: .bottom, step: 2), CGRect(x: 0, y: 0, width: 1, height: 2 * third), accuracy: 1e-9)
    }
}

// MARK: - Gaps

final class WindowGapTests: XCTestCase {

    private let visible = CGRect(x: 0, y: 0, width: 1000, height: 800)

    func testZeroGapIsRawZone() {
        let r = WindowGeometry.frame(unitRect: CGRect(x: 0.5, y: 0, width: 0.5, height: 1), in: visible, gap: 0)
        assertRectEqual(r, CGRect(x: 500, y: 0, width: 500, height: 800), accuracy: 1e-9)
    }

    func testFullGapAtEdgesHalfGapBetweenNeighbours() {
        let gap: CGFloat = 10
        let left  = WindowGeometry.frame(unitRect: CGRect(x: 0,   y: 0, width: 0.5, height: 1), in: visible, gap: gap)
        let right = WindowGeometry.frame(unitRect: CGRect(x: 0.5, y: 0, width: 0.5, height: 1), in: visible, gap: gap)
        assertRectEqual(left,  CGRect(x: 10,  y: 10, width: 485, height: 780), accuracy: 1e-9)
        assertRectEqual(right, CGRect(x: 505, y: 10, width: 485, height: 780), accuracy: 1e-9)
        XCTAssertEqual(right.minX - left.maxX, gap, accuracy: 1e-9)  // exactly one gap apart
    }

    func testThreeColumnsAreEvenlySpaced() {
        let gap: CGFloat = 12
        let layout = ThreeColumns()
        let frames = layout.zones.map { WindowGeometry.frame(unitRect: $0.unitRect, in: visible, gap: gap) }
        XCTAssertEqual(frames[0].minX - visible.minX, gap, accuracy: 1e-9)
        XCTAssertEqual(frames[1].minX - frames[0].maxX, gap, accuracy: 1e-9)
        XCTAssertEqual(frames[2].minX - frames[1].maxX, gap, accuracy: 1e-9)
        XCTAssertEqual(visible.maxX - frames[2].maxX, gap, accuracy: 1e-9)
    }

    func testQuadGridVerticalSpacing() {
        let gap: CGFloat = 8
        let top    = WindowGeometry.frame(unitRect: CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5), in: visible, gap: gap)
        let bottom = WindowGeometry.frame(unitRect: CGRect(x: 0, y: 0,   width: 0.5, height: 0.5), in: visible, gap: gap)
        XCTAssertEqual(top.minY - bottom.maxY, gap, accuracy: 1e-9)
        XCTAssertEqual(visible.maxY - top.maxY, gap, accuracy: 1e-9)
        XCTAssertEqual(bottom.minY - visible.minY, gap, accuracy: 1e-9)
    }

    func testHugeGapNeverCollapsesZone() {
        let r = WindowGeometry.frame(unitRect: CGRect(x: 0, y: 0, width: 0.05, height: 1), in: visible, gap: 40)
        XCTAssertGreaterThan(r.width, 0)
        XCTAssertGreaterThan(r.height, 0)
    }

    func testUnitRectInverseUndoesGap() {
        for gap in [CGFloat(0), 10, 24] {
            for unit in [CGRect(x: 0, y: 0, width: 0.5, height: 1),
                         CGRect(x: 1.0 / 3, y: 0, width: 1.0 / 3, height: 1),
                         CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)] {
                let f = WindowGeometry.frame(unitRect: unit, in: visible, gap: gap)
                let back = WindowGeometry.unitRect(ofSnappedFrame: f, in: visible, gap: gap)
                assertRectEqual(back, unit, accuracy: 1e-6)
            }
        }
    }
}

// MARK: - Displays

final class DisplayMappingTests: XCTestCase {

    func testDisplayOrderLeftToRightThenTopToBottom() {
        let frames = [
            CGRect(x: 0,     y: 0,    width: 1440, height: 900),   // 0: primary
            CGRect(x: -1920, y: 0,    width: 1920, height: 1080),  // 1: left
            CGRect(x: 1440,  y: -200, width: 1080, height: 1920),  // 2: right
            CGRect(x: 0,     y: 900,  width: 1440, height: 900)   // 3: above primary
        ]
        XCTAssertEqual(WindowGeometry.displayOrder(of: frames), [1, 3, 0, 2])
    }

    func testNextAndPreviousWrap() {
        let order = [1, 3, 0, 2]
        XCTAssertEqual(WindowGeometry.display(after: 0, offset: 1, in: order), 2)
        XCTAssertEqual(WindowGeometry.display(after: 2, offset: 1, in: order), 1)
        XCTAssertEqual(WindowGeometry.display(after: 1, offset: -1, in: order), 2)
        XCTAssertNil(WindowGeometry.display(after: 9, offset: 1, in: order))
    }

    func testProportionalFrameScalesIntoOtherDisplay() {
        let from = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let to   = CGRect(x: 1000, y: 100, width: 2000, height: 1200)
        let win  = CGRect(x: 100, y: 200, width: 500, height: 400)
        let r = WindowGeometry.proportionalFrame(win, from: from, to: to)
        assertRectEqual(r, CGRect(x: 1200, y: 400, width: 1000, height: 600), accuracy: 1e-9)
    }

    func testProportionalFrameStaysInside() {
        let from = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let to   = CGRect(x: 1000, y: 0, width: 800, height: 600)
        let win  = CGRect(x: 900, y: 700, width: 300, height: 300)  // hangs off `from`
        let r = WindowGeometry.proportionalFrame(win, from: from, to: to)
        XCTAssertTrue(to.contains(r))
    }

    func testSnappedRegionLandsInSameRegion() {
        let other = CGRect(x: 1440, y: 0, width: 2560, height: 1415)
        let unit = CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        let r = WindowGeometry.frame(unitRect: unit, in: other, gap: 0)
        assertRectEqual(r, CGRect(x: 2720, y: 0, width: 1280, height: 1415), accuracy: 1e-9)
    }
}

// MARK: - Drag detection and restore-on-drag-out

final class DragTests: XCTestCase {

    private let down = CGRect(x: 100, y: 100, width: 800, height: 600)

    func testWindowThatMovesIsADrag() {
        XCTAssertEqual(DragMoveDetector.decide(downFrame: down, current: down.offsetBy(dx: 9, dy: 2),
                                               checks: 0, distance: 9), .windowMoved)
    }

    func testResizeIsNotAMove() {
        var resized = down
        resized.size.width += 9
        XCTAssertEqual(DragMoveDetector.decide(downFrame: down, current: resized, checks: 0, distance: 9), .notAMove)
    }

    func testStillWindowIsUndecidedThenGivesUp() {
        XCTAssertEqual(DragMoveDetector.decide(downFrame: down, current: down, checks: 0, distance: 10), .undecided)
        XCTAssertEqual(DragMoveDetector.decide(downFrame: down, current: down,
                                               checks: DragMoveDetector.maxChecks, distance: 10), .notAMove)
        XCTAssertEqual(DragMoveDetector.decide(downFrame: down, current: down, checks: 1,
                                               distance: DragMoveDetector.giveUpDistance + 1), .notAMove)
    }

    func testClosedWindowIsNotAMove() {
        XCTAssertEqual(DragMoveDetector.decide(downFrame: down, current: nil, checks: 0, distance: 10), .notAMove)
    }

    func testRestoredFrameKeepsCursorAtSameRelativeX() {
        let snapped = CGRect(x: 0, y: 25, width: 1000, height: 875)
        let grab = CGPoint(x: 250, y: 35)      // a quarter across, 10 pt below the top
        let cursor = CGPoint(x: 300, y: 60)    // where the mouse is now
        let r = WindowGeometry.restoredDragFrame(restoredSize: CGSize(width: 600, height: 400),
                                                 downFrame: snapped, grab: grab, cursor: cursor)
        assertRectEqual(r, CGRect(x: 150, y: 50, width: 600, height: 400), accuracy: 1e-9)
        XCTAssertEqual((cursor.x - r.minX) / r.width, 0.25, accuracy: 1e-9)
    }

    func testHistoryKnowsWhetherWindowIsStillSnapped() {
        let history = WindowHistory()
        let snapped = CGRect(x: 0, y: 25, width: 720, height: 875)
        history.markSnapped(windowID: 7, frame: snapped, unitRect: nil)
        XCTAssertTrue(history.isSnapped(windowID: 7, currentFrame: snapped))
        XCTAssertFalse(history.isSnapped(windowID: 7, currentFrame: snapped.offsetBy(dx: 30, dy: 0)))
        XCTAssertTrue(history.isSnapped(windowID: 7, currentFrame: snapped.offsetBy(dx: 10, dy: 0), cursorDrift: 16))
        XCTAssertFalse(history.isSnapped(windowID: 8, currentFrame: snapped))
    }

    func testPreSnapFrameIsReplacedAfterUserMovesWindow() {
        let history = WindowHistory()
        let original = CGRect(x: 200, y: 200, width: 600, height: 400)
        let snapped  = CGRect(x: 0, y: 25, width: 720, height: 875)
        history.recordPreSnap(windowID: 1, currentFrame: original)
        history.markSnapped(windowID: 1, frame: snapped, unitRect: nil)
        // Re-snapping while still snapped keeps the first original.
        history.recordPreSnap(windowID: 1, currentFrame: snapped)
        XCTAssertEqual(history.original(for: 1), original)
        // After the user moved it elsewhere, the new spot is the original.
        let moved = CGRect(x: 400, y: 300, width: 500, height: 500)
        history.recordPreSnap(windowID: 1, currentFrame: moved)
        XCTAssertEqual(history.original(for: 1), moved)
    }
}

// MARK: - Actions

final class HotkeyActionTests: XCTestCase {

    func testThirdsLandscapeAndPortrait() {
        let t: CGFloat = 1.0 / 3
        assertRectEqual(HotkeyAction.firstThird.thirdsUnitRect(portrait: false)!, CGRect(x: 0, y: 0, width: t, height: 1), accuracy: 1e-9)
        assertRectEqual(HotkeyAction.lastTwoThirds.thirdsUnitRect(portrait: false)!, CGRect(x: t, y: 0, width: 2 * t, height: 1), accuracy: 1e-9)
        // Portrait: rows, first = top (Y-up, so the high end).
        assertRectEqual(HotkeyAction.firstThird.thirdsUnitRect(portrait: true)!, CGRect(x: 0, y: 2 * t, width: 1, height: t), accuracy: 1e-9)
        assertRectEqual(HotkeyAction.lastThird.thirdsUnitRect(portrait: true)!, CGRect(x: 0, y: 0, width: 1, height: t), accuracy: 1e-9)
        XCTAssertNil(HotkeyAction.snapLeft.thirdsUnitRect(portrait: false))
    }

    func testEveryActionHasAGroupAndAName() {
        for action in HotkeyAction.allCases {
            XCTAssertTrue(HotkeyGroup.allCases.contains(action.group))
            XCTAssertFalse(action.displayName.isEmpty)
            XCTAssertFalse(action.symbolName.isEmpty)
        }
    }

    func testDefaultShortcutsDontCollide() {
        let defaults = HotkeyAction.allCases.compactMap { $0.shortcutName.defaultShortcut }
        XCTAssertEqual(Set(defaults).count, defaults.count)
    }
}

/// Compare two rects field by field. A free function on purpose: an
/// `XCTestCase` method named `XCTAssertEqual` would shadow XCTest's global
/// `XCTAssertEqual` overloads inside every test class and stop them compiling.
func assertRectEqual(_ lhs: CGRect, _ rhs: CGRect, accuracy: CGFloat,
                     file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(lhs.minX, rhs.minX, accuracy: accuracy, "minX", file: file, line: line)
    XCTAssertEqual(lhs.minY, rhs.minY, accuracy: accuracy, "minY", file: file, line: line)
    XCTAssertEqual(lhs.width, rhs.width, accuracy: accuracy, "width", file: file, line: line)
    XCTAssertEqual(lhs.height, rhs.height, accuracy: accuracy, "height", file: file, line: line)
}
