import Cocoa
import SwiftUI

/// The Layout Picker (⌃⌥L): a keyboard-first palette. Step one picks a
/// layout; step two places windows into its zones, pre-filled with a sensible
/// guess so Return alone usually does the right thing.
final class LayoutPickerWindow: NSPanel {

    static let size = NSSize(width: 700, height: 480)

    private let windowManager: WindowManager
    private var model: LayoutPickerModel?
    private var keyMonitor: Any?
    private var clickOutsideMonitor: Any?
    /// Screen of the window you were working in when the picker opened. The
    /// picker appears there and the layout is applied there.
    private var targetScreen: NSScreen?
    private var isClosing = false

    init(windowManager: WindowManager) {
        self.windowManager = windowManager
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )
        level = .floating
        isMovableByWindowBackground = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .transient]
    }

    // NSPanel + .nonactivatingPanel returns NO from canBecomeKey by default —
    // forcing this on lets the picker receive keys without stealing focus
    // from (activating over) the app you were using.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Opens the picker, or closes it if it's already open (so the hotkey
    /// toggles).
    func show() {
        if isVisible && !isClosing {
            close()
            return
        }

        let custom = Defaults.customLayouts.map { AnyLayoutTemplate($0) }
        let model = LayoutPickerModel(builtIn: builtInLayouts,
                                      custom: custom,
                                      windows: windowManager.enumerateWindows())
        model.onApply = { [weak self] layout, pairs in self?.apply(layout, pairs) }
        model.onClose = { [weak self] in self?.close() }
        self.model = model

        let hosting = NSHostingView(rootView: LayoutPickerRootView(model: model))
        hosting.sizingOptions = []
        hosting.frame = NSRect(origin: .zero, size: Self.size)
        contentView = hosting

        position()
        isClosing = false
        PanelTransition.present(self)
        makeKey()
        installMonitors()
    }

    override func close() {
        guard !isClosing else { return }
        isClosing = true
        removeMonitors()
        PanelTransition.dismiss(self, shouldOrderOut: { [weak self] in self?.isClosing ?? false })
    }

    /// Clicking another app takes key status away. Treat that like clicking
    /// outside a popover: the picker goes away.
    override func resignKey() {
        super.resignKey()
        if isVisible && !isClosing { close() }
    }

    private func apply(_ layout: AnyLayoutTemplate, _ pairs: [(LayoutZone, WindowInfo)]) {
        let screen = targetScreen ?? NSScreen.main ?? NSScreen.screens[0]
        close()
        for (zone, window) in pairs {
            windowManager.snap(window, to: layout.quartzFrame(for: zone, on: screen))
        }
    }

    /// Centered on the front window's screen, a little above the middle, the
    /// way Spotlight sits.
    private func position() {
        let screen: NSScreen
        if let frontApp = NSWorkspace.shared.frontmostApplication,
           let frontWin = windowManager.enumerateWindows().first(where: { $0.pid == frontApp.processIdentifier }) {
            screen = ScreenManager.bestScreen(for: frontWin.frame)
        } else {
            screen = NSScreen.main ?? NSScreen.screens[0]
        }
        targetScreen = screen
        let sv = screen.visibleFrame
        let x = sv.midX - frame.width / 2
        let y = min(sv.maxY - frame.height - 24, sv.midY - frame.height / 2 + sv.height * 0.08)
        setFrameOrigin(NSPoint(x: x, y: max(sv.minY + 24, y)))
    }

    // MARK: Monitors

    private func installMonitors() {
        removeMonitors()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isKeyWindow, !self.isClosing, let model = self.model else { return event }
            return model.handleKey(event) ? nil : event
        }
        clickOutsideMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            if !self.frame.contains(NSEvent.mouseLocation) {
                self.close()
            }
            return event
        }
    }

    private func removeMonitors() {
        for m in [keyMonitor, clickOutsideMonitor].compactMap({ $0 }) {
            NSEvent.removeMonitor(m)
        }
        keyMonitor = nil
        clickOutsideMonitor = nil
    }
}

// MARK: - Model

final class LayoutPickerModel: ObservableObject {

    enum Step { case chooseLayout, arrange }

    static let columns = 4

    let builtIn: [AnyLayoutTemplate]
    let custom: [AnyLayoutTemplate]
    let layouts: [AnyLayoutTemplate]
    /// Open windows, front to back.
    let windows: [WindowInfo]

    @Published var step: Step = .chooseLayout
    @Published var highlighted = 0
    @Published private(set) var layout: AnyLayoutTemplate?
    /// zone id → window
    @Published var assignments: [String: WindowInfo] = [:]
    @Published var activeZoneID: String?

    var onApply: (AnyLayoutTemplate, [(LayoutZone, WindowInfo)]) -> Void = { _, _ in }
    var onClose: () -> Void = {}

    init(builtIn: [AnyLayoutTemplate], custom: [AnyLayoutTemplate], windows: [WindowInfo]) {
        self.builtIn = builtIn
        self.custom = custom
        self.layouts = builtIn + custom
        self.windows = windows
    }

    // MARK: Step 1

    func choose(_ index: Int) {
        guard layouts.indices.contains(index) else { return }
        highlighted = index
        let chosen = layouts[index]

        // One-zone layouts (Full Screen) have nothing to arrange: apply to
        // the front window straight away.
        if chosen.zones.count == 1 {
            if let front = windows.first { onApply(chosen, [(chosen.zones[0], front)]) }
            return
        }

        layout = chosen
        assignments = Self.suggestedAssignments(for: chosen, windows: windows)
        let zones = Self.readingOrder(chosen.zones)
        activeZoneID = zones.first(where: { assignments[$0.id] == nil })?.id ?? zones.first?.id
        withAnimation(Theme.Motion.snappy) { step = .arrange }
    }

    // MARK: Step 2

    func back() {
        withAnimation(Theme.Motion.snappy) { step = .chooseLayout }
    }

    /// Put `window` in the active zone. A window can only be in one zone, so
    /// if it was somewhere else the two zones swap occupants.
    func assign(_ window: WindowInfo) {
        guard let zoneID = activeZoneID else { return }
        withAnimation(Theme.Motion.snappy) {
            let previous = assignments[zoneID]
            if let otherZone = assignments.first(where: { $0.value == window && $0.key != zoneID })?.key {
                assignments[otherZone] = previous
            }
            assignments[zoneID] = window
            advanceToNextEmptyZone(after: zoneID)
        }
    }

    func clearActiveZone() {
        guard let zoneID = activeZoneID else { return }
        withAnimation(Theme.Motion.snappy) { _ = assignments.removeValue(forKey: zoneID) }
    }

    func selectZone(_ zoneID: String) {
        withAnimation(Theme.Motion.snappy) { activeZoneID = zoneID }
    }

    func apply() {
        guard let layout else { return }
        let pairs = layout.zones.compactMap { zone in assignments[zone.id].map { (zone, $0) } }
        guard !pairs.isEmpty else { return }
        onApply(layout, pairs)
    }

    /// Zone label a window is currently assigned to, for the window list.
    func zoneLabel(for window: WindowInfo) -> String? {
        guard let layout, let id = assignments.first(where: { $0.value == window })?.key else { return nil }
        return layout.zones.first(where: { $0.id == id })?.label
    }

    var activeZone: LayoutZone? {
        layout?.zones.first(where: { $0.id == activeZoneID })
    }

    private func advanceToNextEmptyZone(after zoneID: String) {
        guard let layout else { return }
        let zones = Self.readingOrder(layout.zones)
        guard let start = zones.firstIndex(where: { $0.id == zoneID }) else { return }
        for offset in 1..<max(zones.count, 1) {
            let zone = zones[(start + offset) % zones.count]
            if assignments[zone.id] == nil {
                activeZoneID = zone.id
                return
            }
        }
    }

    private func cycleZone(by delta: Int) {
        guard let layout else { return }
        let zones = Self.readingOrder(layout.zones)
        guard !zones.isEmpty else { return }
        let current = zones.firstIndex(where: { $0.id == activeZoneID }) ?? 0
        let next = (current + delta + zones.count) % zones.count
        selectZone(zones[next].id)
    }

    // MARK: Smart defaults

    /// The biggest zone gets the frontmost window (the one you were just
    /// using usually deserves the main slot), the next biggest the next
    /// window, and so on. Ties go in reading order.
    static func suggestedAssignments(for layout: AnyLayoutTemplate, windows: [WindowInfo]) -> [String: WindowInfo] {
        let reading = readingOrder(layout.zones)
        let byArea = reading.enumerated().sorted { a, b in
            let areaA = a.element.unitRect.width * a.element.unitRect.height
            let areaB = b.element.unitRect.width * b.element.unitRect.height
            if abs(areaA - areaB) > 0.0001 { return areaA > areaB }
            return a.offset < b.offset
        }.map(\.element)
        var result: [String: WindowInfo] = [:]
        for (zone, window) in zip(byArea, windows) {
            result[zone.id] = window
        }
        return result
    }

    /// Top-to-bottom, then left-to-right. `unitRect` is Y-up, so a higher
    /// maxY means nearer the top of the screen.
    static func readingOrder(_ zones: [LayoutZone]) -> [LayoutZone] {
        zones.sorted { a, b in
            if abs(a.unitRect.maxY - b.unitRect.maxY) > 0.001 { return a.unitRect.maxY > b.unitRect.maxY }
            return a.unitRect.minX < b.unitRect.minX
        }
    }

    // MARK: Keyboard

    private enum Key {
        static let tab: UInt16 = 48, space: UInt16 = 49, delete: UInt16 = 51, escape: UInt16 = 53
        static let returnKey: UInt16 = 36, enter: UInt16 = 76, forwardDelete: UInt16 = 117
        static let left: UInt16 = 123, right: UInt16 = 124, down: UInt16 = 125, up: UInt16 = 126
    }

    /// Returns true when the key was handled.
    func handleKey(_ event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection([.command, .control, .option])
        if mods == .command, event.charactersIgnoringModifiers == "w" {
            onClose()
            return true
        }
        guard mods.isEmpty else { return false }

        let digit = event.charactersIgnoringModifiers.flatMap { Int($0) }.flatMap { (1...9).contains($0) ? $0 : nil }

        switch step {
        case .chooseLayout:
            if let digit { choose(digit - 1); return true }
            switch event.keyCode {
            case Key.escape:                       onClose()
            case Key.returnKey, Key.enter, Key.space: choose(highlighted)
            case Key.left:                         moveHighlight(by: -1)
            case Key.right:                        moveHighlight(by: 1)
            case Key.up:                           moveHighlight(by: -Self.columns)
            case Key.down:                         moveHighlight(by: Self.columns)
            default:                               return false
            }
            return true

        case .arrange:
            if let digit {
                if windows.indices.contains(digit - 1) { assign(windows[digit - 1]) }
                return true
            }
            switch event.keyCode {
            case Key.escape:                 back()
            case Key.returnKey, Key.enter:   apply()
            case Key.tab:                    cycleZone(by: event.modifierFlags.contains(.shift) ? -1 : 1)
            case Key.right, Key.down:        cycleZone(by: 1)
            case Key.left, Key.up:           cycleZone(by: -1)
            case Key.delete, Key.forwardDelete: clearActiveZone()
            default:                         return false
            }
            return true
        }
    }

    private func moveHighlight(by delta: Int) {
        let next = highlighted + delta
        guard layouts.indices.contains(next) else { return }
        highlighted = next
    }
}
