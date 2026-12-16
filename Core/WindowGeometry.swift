import CoreGraphics

/// Pure geometry used by every snap path. Nothing in here touches AppKit,
/// the Accessibility API or user defaults, so it can be unit tested with
/// plain rects.
///
/// Unless a function says otherwise, rects are in AppKit-style Y-up
/// coordinates (the same convention as `NSScreen.visibleFrame` and
/// `LayoutZone.unitRect`).
enum WindowGeometry {

    /// How close (in unit space) a zone edge must be to 0 or 1 to count as
    /// touching the screen edge. Absorbs float error like 1/3 + 2/3.
    static let unitEdgeEpsilon: CGFloat = 0.001

    /// Smallest width/height a gap may shrink a zone to.
    static let minimumGappedSide: CGFloat = 40

    // MARK: - Zones and gaps

    /// The frame of `unitRect` inside `visible`, with `gap` points of space
    /// around it: the full gap where the zone touches an edge of `visible`,
    /// half a gap on sides that face another zone. Two adjacent zones each
    /// give up half a gap, so neighbours end up exactly one gap apart and
    /// every window is one gap away from the screen edges.
    static func frame(unitRect u: CGRect, in visible: CGRect, gap: CGFloat) -> CGRect {
        let raw = CGRect(
            x: visible.minX + u.minX * visible.width,
            y: visible.minY + u.minY * visible.height,
            width:  u.width  * visible.width,
            height: u.height * visible.height
        )
        guard gap > 0 else { return raw }

        let insets = gapInsets(for: u, gap: gap)
        var r = CGRect(
            x: raw.minX + insets.left,
            y: raw.minY + insets.bottom,
            width:  raw.width  - insets.left - insets.right,
            height: raw.height - insets.bottom - insets.top
        )
        // A huge gap on a tiny zone must not invert or collapse the window:
        // keep a usable minimum, centred on the zone.
        let minW = min(minimumGappedSide, raw.width)
        let minH = min(minimumGappedSide, raw.height)
        if r.size.width < minW {
            r.origin.x = raw.midX - minW / 2
            r.size.width = minW
        }
        if r.size.height < minH {
            r.origin.y = raw.midY - minH / 2
            r.size.height = minH
        }
        return r
    }

    /// Per-side insets a gap produces for a zone (Y-up: `top` is the maxY side).
    static func gapInsets(for u: CGRect, gap: CGFloat) -> (left: CGFloat, right: CGFloat, bottom: CGFloat, top: CGFloat) {
        let half = gap / 2
        return (
            left:   u.minX <= unitEdgeEpsilon       ? gap : half,
            right:  u.maxX >= 1 - unitEdgeEpsilon   ? gap : half,
            bottom: u.minY <= unitEdgeEpsilon       ? gap : half,
            top:    u.maxY >= 1 - unitEdgeEpsilon   ? gap : half
        )
    }

    /// Inverse of `frame(unitRect:in:gap:)`: the unit rect a snapped frame
    /// came from. A side sitting (about) one gap from the screen edge is
    /// treated as touching it; any other side is assumed to carry half a gap.
    /// With `gap == 0` this is a plain normalisation.
    static func unitRect(ofSnappedFrame f: CGRect, in visible: CGRect, gap: CGFloat,
                         tolerance: CGFloat = 2) -> CGRect {
        guard visible.width > 0, visible.height > 0 else { return .zero }
        let half = gap / 2
        func near(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) <= tolerance }

        let minX = near(f.minX - visible.minX, gap) || f.minX <= visible.minX ? visible.minX : f.minX - half
        let maxX = near(visible.maxX - f.maxX, gap) || f.maxX >= visible.maxX ? visible.maxX : f.maxX + half
        let minY = near(f.minY - visible.minY, gap) || f.minY <= visible.minY ? visible.minY : f.minY - half
        let maxY = near(visible.maxY - f.maxY, gap) || f.maxY >= visible.maxY ? visible.maxY : f.maxY + half

        return CGRect(
            x: (minX - visible.minX) / visible.width,
            y: (minY - visible.minY) / visible.height,
            width:  (maxX - minX) / visible.width,
            height: (maxY - minY) / visible.height
        )
    }

    // MARK: - Moving between displays

    /// Map `frame` from one visible frame into another, scaling position and
    /// size by the ratio of the two, then keep it inside `to`.
    static func proportionalFrame(_ frame: CGRect, from: CGRect, to: CGRect) -> CGRect {
        guard from.width > 0, from.height > 0 else { return clamp(frame, into: to) }
        let sx = to.width / from.width
        let sy = to.height / from.height
        let mapped = CGRect(
            x: to.minX + (frame.minX - from.minX) * sx,
            y: to.minY + (frame.minY - from.minY) * sy,
            width:  frame.width  * sx,
            height: frame.height * sy
        )
        return clamp(mapped, into: to)
    }

    /// Shrink `frame` to fit `bounds` if it's bigger, then slide it inside.
    static func clamp(_ frame: CGRect, into bounds: CGRect) -> CGRect {
        var r = frame
        r.size.width  = min(r.width,  bounds.width)
        r.size.height = min(r.height, bounds.height)
        r.origin.x = min(max(r.minX, bounds.minX), bounds.maxX - r.width)
        r.origin.y = min(max(r.minY, bounds.minY), bounds.maxY - r.height)
        return r
    }

    /// `size` centred in `bounds` (shrunk to fit first).
    static func centered(size: CGSize, in bounds: CGRect) -> CGRect {
        let w = min(size.width, bounds.width)
        let h = min(size.height, bounds.height)
        return CGRect(x: bounds.midX - w / 2, y: bounds.midY - h / 2, width: w, height: h)
    }

    /// Display order for "next / previous display": left to right, and top
    /// to bottom for displays stacked in the same column. Takes AppKit
    /// screen frames (Y-up) and returns their indices in that order.
    static func displayOrder(of frames: [CGRect]) -> [Int] {
        frames.indices.sorted { a, b in
            let fa = frames[a], fb = frames[b]
            if abs(fa.minX - fb.minX) > 1 { return fa.minX < fb.minX }
            if abs(fa.maxY - fb.maxY) > 1 { return fa.maxY > fb.maxY }  // higher first
            return a < b
        }
    }

    /// The display `offset` steps from `current` in `order`, wrapping round.
    static func display(after current: Int, offset: Int, in order: [Int]) -> Int? {
        guard let pos = order.firstIndex(of: current), !order.isEmpty else { return nil }
        let n = order.count
        return order[((pos + offset) % n + n) % n]
    }

    // MARK: - Restore size on drag-out

    /// Where a snapped window should go when the user starts dragging it and
    /// it's restored to `restoredSize`: the cursor keeps the same relative x
    /// position across the title bar and the same distance from the top.
    ///
    /// Quartz coordinates (Y-down): `downFrame` is the window at mouse-down,
    /// `grab` the mouse-down point, `cursor` where the mouse is now.
    static func restoredDragFrame(restoredSize: CGSize, downFrame: CGRect,
                                  grab: CGPoint, cursor: CGPoint) -> CGRect {
        let relX = downFrame.width > 0
            ? min(max((grab.x - downFrame.minX) / downFrame.width, 0), 1)
            : 0.5
        // Distance from the window's top edge to the grab point. Keep it, but
        // never let it fall outside the restored window.
        let fromTop = min(max(grab.y - downFrame.minY, 0), max(restoredSize.height - 1, 0))
        return CGRect(
            x: cursor.x - relX * restoredSize.width,
            y: cursor.y - fromTop,
            width: restoredSize.width,
            height: restoredSize.height
        )
    }

    // MARK: - Frame comparison

    static func approximatelyEqual(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 2) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }
}

// MARK: - Drag detection

/// Decides whether a mouse drag is moving a window, by watching whether the
/// window under the mouse-down point actually moves. This replaces a fixed
/// "title bar is 30 pt tall" guess, which missed tall unified toolbars and
/// misfired on clicks just below short title bars.
enum DragMoveDetector {

    enum Decision: Equatable {
        /// Not sure yet: check again on the next drag event.
        case undecided
        /// The window is following the mouse: this is a window drag.
        case windowMoved
        /// Text selection, a resize, a tab tear-off, a closed window...
        case notAMove
    }

    /// Give up after this many checks past the minimum distance...
    static let maxChecks = 12
    /// ...or once the cursor is this far from the mouse-down point.
    static let giveUpDistance: CGFloat = 80

    /// `downFrame` is the window's frame at mouse-down, `current` its frame
    /// now (nil if it's gone), both in the same coordinates. `checks` is how
    /// many times this drag was already undecided; `distance` how far the
    /// cursor has travelled.
    static func decide(downFrame: CGRect, current: CGRect?, checks: Int,
                       distance: CGFloat) -> Decision {
        guard let current else { return .notAMove }
        let sizeChanged = abs(current.width - downFrame.width) > 1
            || abs(current.height - downFrame.height) > 1
        if sizeChanged { return .notAMove }  // a resize, not a move
        let moved = abs(current.minX - downFrame.minX) >= 1
            || abs(current.minY - downFrame.minY) >= 1
        if moved { return .windowMoved }
        if checks >= maxChecks || distance > giveUpDistance { return .notAMove }
        return .undecided
    }
}
