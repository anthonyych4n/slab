import Cocoa

/// Every window action Slab can perform, in one place. Hotkeys, the menu bar
/// popover and anything else that moves a window come through here, so the UI
/// layer never needs to know how a snap is carried out.
extension WindowManager {

    /// Perform a hotkey action. Returns false for actions that aren't window
    /// operations (opening the Layout Picker), which the caller handles.
    @discardableResult
    func perform(_ action: HotkeyAction) -> Bool {
        switch action {
        case .snapLeft:     snapFrontmost(to: .leftHalf)
        case .snapRight:    snapFrontmost(to: .rightHalf)
        case .snapTop:      snapFrontmost(to: .topHalf)
        case .snapBottom:   snapFrontmost(to: .bottomHalf)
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
        guard let window = focusedWindow(of: app ?? NSWorkspace.shared.frontmostApplication) else { return }
        let screen = ScreenManager.bestScreen(for: window.frame)
        snap(window, to: layout.quartzFrame(for: zone, on: screen))
    }
}
