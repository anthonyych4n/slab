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
        case .firstThird, .centerThird, .lastThird, .firstTwoThirds, .lastTwoThirds:
            snapFrontmostThird(action)
        case .centerWindow:    centerFrontmost()
        case .almostMaximize:  almostMaximizeFrontmost()
        case .nextDisplay:     moveFrontmostToDisplay(offset: 1)
        case .previousDisplay: moveFrontmostToDisplay(offset: -1)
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

    // MARK: - Thirds, center, almost maximize

    /// Thirds are columns on a landscape display, rows on a portrait one.
    private func snapFrontmostThird(_ action: HotkeyAction) {
        guard let win = frontmostWindow() else { return }
        let screen = ScreenManager.bestScreen(for: win.frame)
        guard let unit = action.thirdsUnitRect(portrait: ScreenManager.isPortrait(screen)) else { return }
        snap(win, to: ScreenManager.frame(forUnitRect: unit, on: screen))
    }

    /// Keep the window's size and centre it on its display's visible frame
    /// (shrinking it to fit inside the gap margin if it's too big).
    private func centerFrontmost() {
        guard let win = frontmostWindow() else { return }
        let screen = ScreenManager.bestScreen(for: win.frame)
        snap(win, to: Self.centeredSnapFrame(size: win.frame.size, on: screen))
    }

    static func centeredSnapFrame(size: CGSize, on screen: NSScreen) -> CGRect {
        let gap = Defaults.windowGap
        let bounds = screen.visibleFrame.insetBy(dx: gap, dy: gap)
        return ScreenManager.toQuartz(WindowGeometry.centered(size: size, in: bounds))
    }

    /// About 90% of the visible frame, centred. Not a tile, so no gap.
    private func almostMaximizeFrontmost() {
        guard let win = frontmostWindow() else { return }
        let screen = ScreenManager.bestScreen(for: win.frame)
        snap(win, to: ScreenManager.frame(forUnitRect: HotkeyAction.almostMaximizeUnitRect, on: screen, gap: 0))
    }

    // MARK: - Displays

    /// Move the frontmost window to the next (offset 1) or previous (-1)
    /// display, left to right. A window still in the region Slab snapped it
    /// to lands in the same region there; any other window keeps its
    /// relative position and size, scaled to the other display.
    private func moveFrontmostToDisplay(offset: Int) {
        guard let win = frontmostWindow() else { return }
        let screens = ScreenManager.orderedScreens()
        guard screens.count > 1 else { return }
        let current = ScreenManager.bestScreen(for: win.frame)
        guard let index = screens.firstIndex(of: current),
              let targetIndex = WindowGeometry.display(after: index, offset: offset,
                                                       in: Array(screens.indices))
        else { return }
        let target = screens[targetIndex]
        let from = current.visibleFrame, to = target.visibleFrame

        if win.id != 0,
           history.isSnapped(windowID: win.id, currentFrame: win.frame),
           let unit = history.snapRecord(for: win.id)?.unitRect {
            // Keep Unsnap meaningful: its pre-snap frame moves along with the
            // window instead of pulling it back to the old display.
            let original = history.original(for: win.id)
            snap(win, to: ScreenManager.frame(forUnitRect: unit, on: target))
            if let original {
                let moved = WindowGeometry.proportionalFrame(
                    ScreenManager.toAppKit(original), from: from, to: to)
                history.setOriginal(ScreenManager.toQuartz(moved), for: win.id)
            }
        } else {
            let mapped = WindowGeometry.proportionalFrame(ScreenManager.toAppKit(win.frame), from: from, to: to)
            move(win, to: ScreenManager.toQuartz(mapped))
        }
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
