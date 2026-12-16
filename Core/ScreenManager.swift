import Cocoa

enum ScreenManager {

    /// Height of the primary display (the one with the menu bar, always
    /// `NSScreen.screens.first`). Quartz/AX global coordinates have their
    /// origin at its top-left, AppKit's at its bottom-left, so every
    /// conversion flips around this height, whichever display a point is on.
    /// (`NSScreen.main` would be wrong here: it's the display with the key
    /// window, not the primary one.)
    static var primaryScreenHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }

    /// Find the screen containing the given Quartz point. A point on the
    /// very top row of a display counts as inside it (`NSMouseInRect`
    /// semantics: the cursor at the top edge reports y == frame.maxY in
    /// AppKit), so top-edge snaps work on every display.
    static func screen(containing point: CGPoint) -> NSScreen? {
        let appKitPoint = toAppKit(point)
        return NSScreen.screens.first { NSMouseInRect(appKitPoint, $0.frame, false) }
    }

    /// Convert a point between Quartz (Y-down) and AppKit (Y-up) global
    /// coordinates. The flip is its own inverse.
    static func toQuartz(_ appKitPoint: CGPoint) -> CGPoint {
        CGPoint(x: appKitPoint.x, y: primaryScreenHeight - appKitPoint.y)
    }

    static func toAppKit(_ quartzPoint: CGPoint) -> CGPoint {
        CGPoint(x: quartzPoint.x, y: primaryScreenHeight - quartzPoint.y)
    }

    /// Convert an NSScreen.visibleFrame rect (AppKit: bottom-left origin, Y up)
    /// to Quartz/AX coordinates (top-left of main screen, Y down).
    static func toQuartz(_ appKitRect: CGRect) -> CGRect {
        CGRect(
            x: appKitRect.minX,
            y: primaryScreenHeight - appKitRect.minY - appKitRect.height,
            width: appKitRect.width,
            height: appKitRect.height
        )
    }

    /// Convert a Quartz rect to AppKit screen coordinates.
    static func toAppKit(_ quartzRect: CGRect) -> CGRect {
        CGRect(
            x: quartzRect.minX,
            y: primaryScreenHeight - quartzRect.minY - quartzRect.height,
            width: quartzRect.width,
            height: quartzRect.height
        )
    }

    /// Compute the Quartz-coordinate target frame for a snap zone on a given
    /// screen, with the window gap applied.
    static func frame(for zone: SnapZone, on screen: NSScreen,
                      gap: CGFloat = Defaults.windowGap) -> CGRect? {
        guard let unit = zone.unitRect else { return nil }
        return frame(forUnitRect: unit, on: screen, gap: gap)
    }

    /// Quartz frame of a Y-up unit rect of the screen's visible frame, with
    /// the window gap applied. Every snap path (hotkeys, drag-to-edge, the
    /// flyout, Layout Picker, Snap Assist, menu bar quick-snap) computes its
    /// target through here or `LayoutTemplate.quartzFrame(for:on:)`, which
    /// shares the same math, so gaps are handled in one place.
    static func frame(forUnitRect unit: CGRect, on screen: NSScreen,
                      gap: CGFloat = Defaults.windowGap) -> CGRect {
        toQuartz(WindowGeometry.frame(unitRect: unit, in: screen.visibleFrame, gap: gap))
    }

    /// The screen containing the majority of the given Quartz-coordinate window frame.
    static func bestScreen(for quartzFrame: CGRect) -> NSScreen {
        let appKitFrame = toAppKit(quartzFrame)
        return NSScreen.screens.max(by: {
            $0.frame.intersection(appKitFrame).area < $1.frame.intersection(appKitFrame).area
        }) ?? NSScreen.main ?? NSScreen.screens[0]
    }

    /// Screens in "next / previous display" order: left to right, top to
    /// bottom within a column.
    static func orderedScreens() -> [NSScreen] {
        let screens = NSScreen.screens
        return WindowGeometry.displayOrder(of: screens.map(\.frame)).map { screens[$0] }
    }
}

// MARK: - Orientation & adjacency

extension ScreenManager {

    /// `true` if the screen's visible area is taller than it is wide.
    static func isPortrait(_ screen: NSScreen) -> Bool {
        let f = screen.visibleFrame
        return f.height > f.width
    }

    /// Whether another screen sits beyond the given edge of `screen`.
    ///
    /// Used to suppress edge hot-zones on internal seams between monitors —
    /// dragging across two side-by-side displays shouldn't trigger a snap;
    /// only outer (desktop-perimeter) edges should.
    ///
    /// Tolerance allows screens that aren't pixel-perfect aligned (mismatched
    /// scaling factors, slightly different heights) to still register as
    /// adjacent.
    static func hasNeighbor(of screen: NSScreen, on edge: ScreenEdge, tolerance: CGFloat = 4) -> Bool {
        let a = screen.frame   // AppKit coords, Y-up
        for other in NSScreen.screens where other != screen {
            let b = other.frame
            // Vertical overlap (any shared Y range) for left/right edges,
            // horizontal overlap for top/bottom edges.
            let verticalOverlap   = max(0, min(a.maxY, b.maxY) - max(a.minY, b.minY))
            let horizontalOverlap = max(0, min(a.maxX, b.maxX) - max(a.minX, b.minX))
            switch edge {
            case .left   where abs(b.maxX - a.minX) <= tolerance && verticalOverlap   > 0: return true
            case .right  where abs(b.minX - a.maxX) <= tolerance && verticalOverlap   > 0: return true
            case .top    where abs(b.minY - a.maxY) <= tolerance && horizontalOverlap > 0: return true
            case .bottom where abs(b.maxY - a.minY) <= tolerance && horizontalOverlap > 0: return true
            default: continue
            }
        }
        return false
    }
}

/// Identifies an edge of an `NSScreen`. Used by `hasNeighbor(of:on:)`.
enum ScreenEdge {
    case left, right, top, bottom
}

private extension CGRect {
    var area: CGFloat { width * height }
}
