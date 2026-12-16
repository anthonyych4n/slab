import Cocoa
import ApplicationServices

final class WindowManager {

    let history = WindowHistory()
    let groupStore = SnapGroupStore()
    /// Repeat-to-cycle state for the half-snap shortcuts (WindowActions.swift).
    var cycleTracker = SnapCycleTracker()

    private var snapsSincePrune = 0

    // MARK: - Enumeration

    /// Returns all visible, normal-layer windows across all apps, front to back.
    func enumerateWindows() -> [WindowInfo] {
        windowDictionaries().compactMap { dict in
            guard let b = Self.basics(of: dict) else { return nil }
            return makeWindowInfo(id: b.id, pid: b.pid, frame: b.frame, dict: dict)
        }
    }

    /// The frontmost normal window under a Quartz point, or nil. Much cheaper
    /// than `enumerateWindows()` (one window list query, and it only builds
    /// a WindowInfo for the hit): SnapDetector calls this on every click.
    func window(at quartzPoint: CGPoint) -> WindowInfo? {
        for dict in windowDictionaries() {
            guard let b = Self.basics(of: dict) else { continue }
            if b.frame.contains(quartzPoint) {
                return makeWindowInfo(id: b.id, pid: b.pid, frame: b.frame, dict: dict)
            }
        }
        return nil
    }

    /// Current Quartz bounds of a window, straight from the window server.
    /// Cheap (no Accessibility round-trip), so it's safe during a drag.
    func currentBounds(of windowID: CGWindowID) -> CGRect? {
        guard windowID != 0,
              let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, windowID) as? [[String: Any]],
              let dict = list.first,
              let raw = dict[kCGWindowBounds as String] as? NSDictionary
        else { return nil }
        return CGRect(dictionaryRepresentation: raw as CFDictionary)
    }

    private func windowDictionaries() -> [[String: Any]] {
        let options = CGWindowListOption([.excludeDesktopElements, .optionOnScreenOnly])
        return CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
    }

    /// ID, owner and bounds of a normal (layer 0), reasonably sized window
    /// that isn't one of Slab's own; nil for anything else.
    private static func basics(of dict: [String: Any]) -> (id: CGWindowID, pid: pid_t, frame: CGRect)? {
        guard
            let windowID = dict[kCGWindowNumber as String] as? CGWindowID,
            let pid      = dict[kCGWindowOwnerPID as String] as? pid_t,
            let layer    = dict[kCGWindowLayer as String] as? Int,
            layer == 0,
            pid != ProcessInfo.processInfo.processIdentifier,
            let boundsRaw = dict[kCGWindowBounds as String] as? NSDictionary,
            let bounds = CGRect(dictionaryRepresentation: boundsRaw as CFDictionary),
            bounds.width > 100, bounds.height > 100
        else { return nil }
        // Fully transparent windows are invisible overlays, not something
        // the user is looking at or dragging.
        if let alpha = dict[kCGWindowAlpha as String] as? Double, alpha <= 0 { return nil }
        return (id: windowID, pid: pid, frame: bounds)
    }

    private func makeWindowInfo(id: CGWindowID, pid: pid_t, frame: CGRect, dict: [String: Any]) -> WindowInfo {
        let app = NSRunningApplication(processIdentifier: pid)
        return WindowInfo(
            id: id,
            pid: pid,
            appName: dict[kCGWindowOwnerName as String] as? String ?? app?.localizedName ?? "",
            windowTitle: dict[kCGWindowName as String] as? String ?? "",
            appBundleID: app?.bundleIdentifier,
            appIcon: app?.icon,
            frame: frame  // Quartz coords
        )
    }

    // MARK: - Snapping

    /// Snap the frontmost window to a snap zone.
    func snapFrontmost(to zone: SnapZone) {
        guard let win = frontmostWindow() else { return }
        let screen = ScreenManager.bestScreen(for: win.frame)
        guard let targetFrame = ScreenManager.frame(for: zone, on: screen) else { return }
        snap(win, to: targetFrame)
    }

    /// Snap any WindowInfo to an explicit Quartz frame.
    ///
    /// This is the single chokepoint every snap (drag, hotkey, flyout,
    /// picker, assist, menu bar) flows through, so the pre-snap frame (for
    /// Unsnap and restore-on-drag-out), the "still snapped" record and the
    /// snap group are all kept here.
    @discardableResult
    func snap(_ window: WindowInfo, to quartzFrame: CGRect) -> CGRect? {
        guard let axWin = resolveAXWindow(for: window) else { return nil }
        let id = window.id
        // Never key history by 0: that's "unknown window", and recording
        // under it is how Unsnap used to restore the wrong window.
        if id != 0 {
            history.recordPreSnap(windowID: id, currentFrame: window.frame)
        }
        let landed = setFrame(axWin, to: quartzFrame) ?? quartzFrame
        if id != 0 {
            let screen = ScreenManager.bestScreen(for: quartzFrame)
            let unit = WindowGeometry.unitRect(
                ofSnappedFrame: ScreenManager.toAppKit(quartzFrame),
                in: screen.visibleFrame,
                gap: Defaults.windowGap
            )
            history.markSnapped(windowID: id, frame: landed, unitRect: unit)
            pruneHistoryOccasionally()
        }
        groupStore.record(window: window, quartzFrame: quartzFrame)
        return landed
    }

    /// Move/resize a window without treating it as a snap (no history, not
    /// "snapped", not part of a snap group). Returns the frame it landed at.
    @discardableResult
    func move(_ window: WindowInfo, to quartzFrame: CGRect) -> CGRect? {
        guard let axWin = resolveAXWindow(for: window) else { return nil }
        return setFrame(axWin, to: quartzFrame) ?? quartzFrame
    }

    /// Restore the frontmost window to its pre-snap frame.
    func unsnapFrontmost() {
        guard let win = frontmostWindow() else { return }
        unsnap(win)
    }

    func unsnap(_ window: WindowInfo) {
        guard window.id != 0,
              let original = history.original(for: window.id),
              let axWin = resolveAXWindow(for: window)
        else { return }
        setFrame(axWin, to: original)
        history.clear(windowID: window.id)
    }

    /// Called when the user starts dragging `window`: if Slab snapped it and
    /// it hasn't been moved since, give it back its pre-snap size, placed so
    /// the cursor keeps its relative spot on the title bar. Returns the new
    /// frame, or nil if nothing was restored.
    ///
    /// `downFrame` is the window's frame at mouse-down, `grab` the mouse-down
    /// point and `cursor` the current mouse position, all Quartz.
    func restorePreSnapSizeForDrag(_ window: WindowInfo, downFrame: CGRect,
                                   grab: CGPoint, cursor: CGPoint, cursorDrift: CGFloat) -> CGRect? {
        guard window.id != 0,
              history.isSnapped(windowID: window.id, currentFrame: downFrame, cursorDrift: cursorDrift),
              let original = history.original(for: window.id),
              abs(original.width - downFrame.width) > 1 || abs(original.height - downFrame.height) > 1
        else { return nil }
        let target = WindowGeometry.restoredDragFrame(
            restoredSize: original.size, downFrame: downFrame, grab: grab, cursor: cursor)
        guard let axWin = resolveAXWindow(for: window) else { return nil }
        let landed = setFrame(axWin, to: target) ?? target
        history.clear(windowID: window.id)
        return landed
    }

    private func pruneHistoryOccasionally() {
        snapsSincePrune += 1
        guard snapsSincePrune >= 50 else { return }
        snapsSincePrune = 0
        let options = CGWindowListOption([.excludeDesktopElements])
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return }
        let live = Set(list.compactMap { $0[kCGWindowNumber as String] as? CGWindowID })
        history.pruneStale(against: live)
    }

    // MARK: - AX Helpers

    /// Set a window's frame and return where it actually ended up (apps can
    /// clamp to a minimum size or snap to their own increments).
    @discardableResult
    private func setFrame(_ axWin: AXUIElement, to frame: CGRect) -> CGRect? {
        var size = frame.size
        var origin = frame.origin

        // Apps with AXEnhancedUserInterface on (Chrome, Electron apps when a
        // screen reader or some utilities have touched them) animate every
        // AX resize, which makes the second size call below land on a
        // half-animated frame. Switch it off around the move.
        var pid: pid_t = 0
        AXUIElementGetPid(axWin, &pid)
        let axApp = AXUIElementCreateApplication(pid)
        let enhancedKey = "AXEnhancedUserInterface" as CFString
        var enhancedRef: CFTypeRef?
        let wasEnhanced = pid != 0
            && AXUIElementCopyAttributeValue(axApp, enhancedKey, &enhancedRef) == .success
            && (enhancedRef as? Bool) == true
        if wasEnhanced {
            AXUIElementSetAttributeValue(axApp, enhancedKey, kCFBooleanFalse)
        }
        defer {
            if wasEnhanced { AXUIElementSetAttributeValue(axApp, enhancedKey, kCFBooleanTrue) }
        }

        // Set size → position → size again.
        // The second size call handles apps that clamp size based on the current screen position.
        if let sv = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(axWin, kAXSizeAttribute as CFString, sv)
        }
        if let pv = AXValueCreate(.cgPoint, &origin) {
            AXUIElementSetAttributeValue(axWin, kAXPositionAttribute as CFString, pv)
        }
        if let sv = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(axWin, kAXSizeAttribute as CFString, sv)
        }
        return Self.frame(of: axWin)
    }

    /// Quartz frame of an AX window, or nil if it can't be read.
    static func frame(of axWin: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?, sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axWin, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(axWin, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posRef, let sizeRef,
              CFGetTypeID(posRef) == AXValueGetTypeID(),
              CFGetTypeID(sizeRef) == AXValueGetTypeID()
        else { return nil }
        var pos = CGPoint.zero, size = CGSize.zero
        // The type-ID checks above make these casts safe (CF types can't use as?).
        // swiftlint:disable force_cast
        guard AXValueGetValue(posRef as! AXValue, .cgPoint, &pos),
              AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
        else { return nil }
        // swiftlint:enable force_cast
        return CGRect(origin: pos, size: size)
    }

    private static func title(of axWin: AXUIElement) -> String {
        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(axWin, kAXTitleAttribute as CFString, &titleRef)
        return titleRef as? String ?? ""
    }

    /// An app's AX element with a short messaging timeout, so a hung app
    /// can't freeze Slab for the default ~6 s on every hotkey.
    private static func axApplication(_ pid: pid_t) -> AXUIElement {
        let axApp = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(axApp, 1.0)
        return axApp
    }

    /// Find the AX window for a WindowInfo. In order of reliability:
    /// 1. the same CGWindowID (exact),
    /// 2. the same frame (preferring a matching title),
    /// 3. a title only one window of the app has,
    /// 4. the closest frame.
    /// Titles alone aren't trusted when several windows share one (or have
    /// none), which used to pick the wrong window.
    private func resolveAXWindow(for window: WindowInfo) -> AXUIElement? {
        let axApp = Self.axApplication(window.pid)
        var windowsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsRef) == .success,
              let windows = windowsRef as? [AXUIElement], !windows.isEmpty
        else { return nil }

        if window.id != 0 {
            if let match = windows.first(where: { AXWindowID.of($0) == window.id }) {
                return match
            }
        }

        let candidates = windows.map { (ax: $0, frame: Self.frame(of: $0), title: Self.title(of: $0)) }

        let sameFrame = candidates.filter {
            guard let f = $0.frame else { return false }
            return WindowGeometry.approximatelyEqual(f, window.frame)
        }
        if let match = sameFrame.first(where: { $0.title == window.windowTitle }) ?? sameFrame.first {
            return match.ax
        }

        if !window.windowTitle.isEmpty {
            let sameTitle = candidates.filter { $0.title == window.windowTitle }
            if sameTitle.count == 1 { return sameTitle[0].ax }
        }

        func distance(_ f: CGRect) -> CGFloat {
            hypot(f.minX - window.frame.minX, f.minY - window.frame.minY)
                + abs(f.width - window.frame.width) + abs(f.height - window.frame.height)
        }
        return candidates
            .compactMap { c in c.frame.map { (ax: c.ax, d: distance($0)) } }
            .min { $0.d < $1.d }?.ax ?? windows.first
    }

    #if !APP_STORE
    /// Use Accessibility titles when macOS omits them from the window server list.
    /// Match only exact window IDs so a private title can't be attached to a different window.
    func accessibilityTitles(for pid: pid_t) -> [CGWindowID: String] {
        let app = Self.axApplication(pid)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return [:] }
        var titles: [CGWindowID: String] = [:]
        for window in windows {
            if let id = AXWindowID.of(window), id != 0 { titles[id] = Self.title(of: window) }
        }
        return titles
    }

    func focus(_ window: WindowInfo) -> Bool {
        guard let app = NSRunningApplication(processIdentifier: window.pid),
              let axWindow = resolveAXWindow(for: window) else { return false }
        let axApp = Self.axApplication(window.pid)
        app.activate(options: [.activateIgnoringOtherApps])
        AXUIElementSetAttributeValue(axWindow, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementSetAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, axWindow)
        return AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString) == .success
    }
    #endif

    func frontmostWindow() -> WindowInfo? {
        focusedWindow(of: NSWorkspace.shared.frontmostApplication)
    }

    /// The focused window of a specific app. The menu bar popover uses this
    /// with the app that was frontmost before the popover opened, because by
    /// the time you click a zone Slab itself is the frontmost app.
    ///
    /// The returned WindowInfo carries the window's real CGWindowID, so
    /// history (Unsnap, cycling, restore-on-drag-out) is kept per window.
    func focusedWindow(of app: NSRunningApplication?) -> WindowInfo? {
        guard let app else { return nil }
        let pid = app.processIdentifier
        let axApp = Self.axApplication(pid)
        var winRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &winRef) == .success,
              let winRef, CFGetTypeID(winRef) == AXUIElementGetTypeID()
        else {
            // Fallback: the app's frontmost on-screen window.
            return enumerateWindows().first { $0.pid == pid }
        }
        // swiftlint:disable:next force_cast
        let axWin = winRef as! AXUIElement  // type ID checked above
        guard let frame = Self.frame(of: axWin) else {
            return enumerateWindows().first { $0.pid == pid }
        }
        let title = Self.title(of: axWin)

        // Prefer the window server's ID for this exact AX element; otherwise
        // match the app's on-screen windows by frame (then title).
        var id = AXWindowID.of(axWin) ?? 0
        if id == 0 {
            let sameFrame = enumerateWindows().filter {
                $0.pid == pid && WindowGeometry.approximatelyEqual($0.frame, frame)
            }
            id = (sameFrame.first { $0.windowTitle == title } ?? sameFrame.first)?.id ?? 0
        }

        return WindowInfo(
            id: id,
            pid: pid,
            appName: app.localizedName ?? "",
            windowTitle: title,
            appBundleID: app.bundleIdentifier,
            appIcon: app.icon,
            frame: frame
        )
    }
}

#if APP_STORE
/// The Mac App Store build uses public API only, so there's no way to read
/// an AX window's CGWindowID; callers fall back to frame/title matching.
enum AXWindowID {
    static func of(_ axWin: AXUIElement) -> CGWindowID? { nil }
}
#else
/// Maps an AX window to its CGWindowID with `_AXUIElementGetWindow`, the
/// private call every macOS window manager uses for this (there's no public
/// equivalent). Looked up at runtime, so if it ever disappears the lookup
/// just returns nil and callers fall back to frame/title matching.
enum AXWindowID {
    private typealias GetWindowFn = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError

    private static let getWindow: GetWindowFn? = {
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)  // RTLD_DEFAULT
        guard let sym = dlsym(rtldDefault, "_AXUIElementGetWindow") else { return nil }
        return unsafeBitCast(sym, to: GetWindowFn.self)
    }()

    static func of(_ axWin: AXUIElement) -> CGWindowID? {
        guard let getWindow else { return nil }
        var id: CGWindowID = 0
        guard getWindow(axWin, &id) == .success, id != 0 else { return nil }
        return id
    }
}
#endif
