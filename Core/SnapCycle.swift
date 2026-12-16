import Foundation
import CoreGraphics

/// Which half-snap is being repeated. Kept separate from `HotkeyAction` so
/// the cycle logic is plain data and easy to test.
enum CycleEdge: Equatable {
    case left, right, top, bottom
}

/// Repeat-to-cycle for the half-snap shortcuts: pressing the same one again
/// on the same window steps its width (left/right) or height (top/bottom)
/// through 1/2 → 1/3 → 2/3 and round again.
///
/// The cycle starts over at 1/2 when a different action was used, when more
/// than `timeout` passed since the last press, or when the window isn't
/// where the last step put it (the user moved it, or something else snapped
/// it, in between).
struct SnapCycleTracker {

    static let fractions: [CGFloat] = [1.0 / 2, 1.0 / 3, 2.0 / 3]
    static let timeout: TimeInterval = 2.0
    static let frameTolerance: CGFloat = 2

    private struct Last {
        var edge: CycleEdge
        var windowID: CGWindowID
        var pid: pid_t
        var frame: CGRect
        var time: Date
        var step: Int
    }

    private var last: Last?

    /// The step (index into `fractions`) to use for this press.
    func step(for edge: CycleEdge, windowID: CGWindowID, pid: pid_t,
              currentFrame: CGRect, now: Date = Date(), enabled: Bool = true) -> Int {
        guard enabled, let last,
              last.edge == edge,
              last.pid == pid,
              last.windowID == windowID,
              now.timeIntervalSince(last.time) <= Self.timeout,
              now >= last.time,
              WindowGeometry.approximatelyEqual(last.frame, currentFrame, tolerance: Self.frameTolerance)
        else { return 0 }
        return (last.step + 1) % Self.fractions.count
    }

    /// Remember a completed press. `frame` is where the window actually
    /// landed (read back after the move), so app-side clamping doesn't look
    /// like the user moving the window.
    mutating func didSnap(edge: CycleEdge, windowID: CGWindowID, pid: pid_t,
                          frame: CGRect, step: Int, now: Date = Date()) {
        last = Last(edge: edge, windowID: windowID, pid: pid, frame: frame, time: now, step: step)
    }

    /// Forget the cycle (another action was used).
    mutating func reset() {
        last = nil
    }

    /// The Y-up unit rect for `edge` at `step`.
    static func unitRect(for edge: CycleEdge, step: Int) -> CGRect {
        let f = fractions[((step % fractions.count) + fractions.count) % fractions.count]
        switch edge {
        case .left:   return CGRect(x: 0,     y: 0,     width: f, height: 1)
        case .right:  return CGRect(x: 1 - f, y: 0,     width: f, height: 1)
        case .top:    return CGRect(x: 0,     y: 1 - f, width: 1, height: f)
        case .bottom: return CGRect(x: 0,     y: 0,     width: 1, height: f)
        }
    }
}
