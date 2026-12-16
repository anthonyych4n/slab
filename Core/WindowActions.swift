import Cocoa

/// Every window action Slab can perform, in one place. Hotkeys, the menu bar
/// popover and anything else that moves a window come through here, so the UI
/// layer never needs to know how a snap is carried out.
extension WindowManager {

    /// Perform a hotkey action. Returns false for actions that aren't window
    /// operations (opening the Layout Picker), which the caller handles.
    @discardableResult
    func perform(_ action: HotkeyAction) -> Bool {
        // Any action other than repeating the same half-snap ends a cycle.
        if action.cycleEdge == nil { cycleTracker.reset() }

        switch action {
        case .snapLeft, .snapRight, .snapTop, .snapBottom:
            if let edge = action.cycleEdge { snapFrontmostHalf(edge) }
        case .snapTopLeft:  snapFrontmost(to: .topLeft)
        case .snapTopRight: snapFrontmost(to: .topRight)
        case .snapBotLeft:  snapFrontmost(to: .bottomLeft)
        case .snapBotRight: snapFrontmost(to: .bottomRight)
        case .snapFull:     snapFrontmost(to: .full)
        case .unsnap:       unsnapFrontmost()
        case .restoreGroup: groupStore.restoreLast(using: self)
        case .openPicker:   return false
        }
        return true
    }

    /// Snap the focused window of `app` into one zone of a layout, on the
    /// screen that window is mostly on. Used by the menu bar quick-snap grid.
    func snapFocusedWindow(of app: NSRunningApplication?, layout: AnyLayoutTemplate, zone: LayoutZone) {
        cycleTracker.reset()
        guard let window = focusedWindow(of: app ?? NSWorkspace.shared.frontmostApplication) else { return }
        let screen = ScreenManager.bestScreen(for: window.frame)
        snap(window, to: layout.quartzFrame(for: zone, on: screen))
    }

    // MARK: - Halves with repeat-to-cycle

    /// Snap the frontmost window to a half; pressed again on the same window
    /// within a couple of seconds, step through 1/3 and 2/3 (when
    /// `Defaults.cycleSizesOnRepeat` is on).
    private func snapFrontmostHalf(_ edge: CycleEdge) {
        guard let win = frontmostWindow() else { return }
        let screen = ScreenManager.bestScreen(for: win.frame)
        let step = cycleTracker.step(
            for: edge, windowID: win.id, pid: win.pid,
            currentFrame: win.frame, enabled: Defaults.cycleSizesOnRepeat)
        let unit = SnapCycleTracker.unitRect(for: edge, step: step)
        let target = ScreenManager.frame(forUnitRect: unit, on: screen)
        guard let landed = snap(win, to: target) else {
            cycleTracker.reset()
            return
        }
        cycleTracker.didSnap(edge: edge, windowID: win.id, pid: win.pid, frame: landed, step: step)
    }
}

extension HotkeyAction {
    /// The half this action snaps to, for repeat-to-cycle; nil for every
    /// action that doesn't cycle.
    var cycleEdge: CycleEdge? {
        switch self {
        case .snapLeft:   return .left
        case .snapRight:  return .right
        case .snapTop:    return .top
        case .snapBottom: return .bottom
        default:          return nil
        }
    }
}
