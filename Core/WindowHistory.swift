import CoreGraphics

/// Remembers, per window, the frame it had before Slab snapped it (for
/// Unsnap and restore-on-drag-out) and the frame Slab last snapped it to (to
/// tell whether it's still snapped or the user has moved it since).
final class WindowHistory {

    /// What Slab last did to a window.
    struct SnapRecord: Equatable {
        /// Quartz frame the window actually ended up with after the snap.
        var frame: CGRect
        /// The region it was snapped to, as a Y-up unit rect of the visible
        /// frame of the display it's on (gaps removed). Used to put it in the
        /// same region on another display.
        var unitRect: CGRect?
    }

    private var history: [CGWindowID: CGRect] = [:]
    private var snaps: [CGWindowID: SnapRecord] = [:]

    /// Record the original frame. Only saves the FIRST call per window ID.
    func record(windowID: CGWindowID, frame: CGRect) {
        if history[windowID] == nil {
            history[windowID] = frame
        }
    }

    /// Record the frame a window has just before a snap. Keeps the existing
    /// pre-snap frame while the window still sits where Slab last put it
    /// (re-snapping a snapped window); replaces it if the user has moved or
    /// resized the window since, so Unsnap goes back to where they left it,
    /// not to a frame from several moves ago.
    func recordPreSnap(windowID: CGWindowID, currentFrame: CGRect) {
        if history[windowID] != nil, !isSnapped(windowID: windowID, currentFrame: currentFrame) {
            history[windowID] = currentFrame
        } else {
            record(windowID: windowID, frame: currentFrame)
        }
    }

    func original(for windowID: CGWindowID) -> CGRect? {
        return history[windowID]
    }

    /// Replace the pre-snap frame (used when a snapped window moves to
    /// another display, so Unsnap restores it there).
    func setOriginal(_ frame: CGRect, for windowID: CGWindowID) {
        history[windowID] = frame
    }

    func markSnapped(windowID: CGWindowID, frame: CGRect, unitRect: CGRect?) {
        snaps[windowID] = SnapRecord(frame: frame, unitRect: unitRect)
    }

    func snapRecord(for windowID: CGWindowID) -> SnapRecord? {
        snaps[windowID]
    }

    /// True while the window is still at the frame Slab last snapped it to.
    /// `cursorDrift` widens the position tolerance for frames read slightly
    /// after a drag began (the size must still match exactly).
    func isSnapped(windowID: CGWindowID, currentFrame: CGRect, cursorDrift: CGFloat = 0) -> Bool {
        guard let snapped = snaps[windowID]?.frame else { return false }
        let tolerance: CGFloat = 2
        let sizeMatches = abs(snapped.width - currentFrame.width) <= tolerance
            && abs(snapped.height - currentFrame.height) <= tolerance
        let drift = hypot(snapped.minX - currentFrame.minX, snapped.minY - currentFrame.minY)
        return sizeMatches && drift <= tolerance + cursorDrift
    }

    func clear(windowID: CGWindowID) {
        history.removeValue(forKey: windowID)
        snaps.removeValue(forKey: windowID)
    }

    /// Remove stale entries for windows that no longer exist.
    func pruneStale(against liveIDs: Set<CGWindowID>) {
        history = history.filter { liveIDs.contains($0.key) }
        snaps = snaps.filter { liveIDs.contains($0.key) }
    }
}
