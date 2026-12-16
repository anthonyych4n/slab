import Cocoa
import SwiftUI
import ApplicationServices

protocol MenuBarControllerDelegate: AnyObject {
    func menuBarDidRequestLayoutPicker()
    func menuBarDidRequestPreferences()
    func menuBarDidRequestRestoreGroup()
    func menuBarHasRestorableGroup() -> Bool
    /// Snap the focused window of `app` (the app that was frontmost when the
    /// popover opened) into `zone` of `layout`.
    func menuBarDidRequestSnap(layout: AnyLayoutTemplate, zone: LayoutZone, in app: NSRunningApplication?)
}

/// The menu bar item. Left-click opens a popover with quick-snap layouts and
/// Slab's actions; right-click (or ⌃-click) shows a plain menu.
final class MenuBarController: NSObject, NSPopoverDelegate {

    weak var delegate: MenuBarControllerDelegate?
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()

    /// The app that was frontmost when the popover opened. By the time you
    /// click a zone Slab is frontmost, so quick-snap targets this app's
    /// focused window, and focus goes back to it afterwards.
    private var targetApp: NSRunningApplication?

    /// When the popover last started closing. Clicking the menu bar icon to
    /// close the popover would otherwise reopen it on mouse-up: the popover
    /// closes on mouse-down (outside click), then the button fires.
    private var lastCloseAt: Date?

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        guard let button = statusItem.button else {
            print("[Slab] ERROR: statusItem.button is nil")
            return
        }
        button.image = SlabMark.menuBarImage()
        button.imagePosition = .imageOnly
        button.toolTip = "Slab"
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
    }

    // MARK: - Clicks

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showContextMenu()
        } else {
            togglePopover(from: sender)
        }
    }

    private func togglePopover(from button: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        if let last = lastCloseAt, Date().timeIntervalSince(last) < 0.3 { return }

        let front = NSWorkspace.shared.frontmostApplication
        if front?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            targetApp = front
        }

        let root = MenuPopoverView(
            targetAppName: targetApp?.localizedName,
            targetAppIcon: targetApp?.icon,
            hasRestorableGroup: delegate?.menuBarHasRestorableGroup() ?? false,
            isTrusted: AXIsProcessTrusted(),
            actions: MenuPopoverActions(
                snap: { [weak self] layout, zone in self?.snap(layout, zone) },
                openPicker: { [weak self] in self?.openPicker() },
                restoreGroup: { [weak self] in self?.closeThen { $0.delegate?.menuBarDidRequestRestoreGroup() } },
                openSettings: { [weak self] in self?.closeThen { $0.delegate?.menuBarDidRequestPreferences() } },
                grantAccess: { [weak self] in self?.closeThen { _ in PermissionsChecker.openAccessibilitySettings() } },
                quit: { NSApp.terminate(nil) }
            )
        )
        let controller = NSHostingController(rootView: root)
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller

        // Activate so the popover gets hover and keyboard events and closes
        // when you click elsewhere.
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func snap(_ layout: AnyLayoutTemplate, _ zone: LayoutZone) {
        let app = targetApp
        popover.performClose(nil)
        delegate?.menuBarDidRequestSnap(layout: layout, zone: zone, in: app)
    }

    /// The picker places windows of the app you were in, so hand focus back
    /// to that app first, then open the picker over it.
    private func openPicker() {
        let app = targetApp
        popover.performClose(nil)
        app?.activate(options: [])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.delegate?.menuBarDidRequestLayoutPicker()
        }
    }

    private func closeThen(_ action: @escaping (MenuBarController) -> Void) {
        popover.performClose(nil)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            action(self)
        }
    }

    // MARK: - NSPopoverDelegate

    func popoverWillClose(_ notification: Notification) {
        lastCloseAt = Date()
    }

    /// Closing the popover with Esc leaves Slab active with no window of its
    /// own, so keyboard focus would be nowhere. Hand it back.
    func popoverDidClose(_ notification: Notification) {
        popover.contentViewController = nil
        let slabHasWindow = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
        if NSApp.isActive && !slabHasWindow {
            targetApp?.activate(options: [])
        }
    }

    // MARK: - Context menu

    private func showContextMenu() {
        let menu = NSMenu()

        let picker = NSMenuItem(title: "Open Layout Picker", action: #selector(menuOpenPicker), keyEquivalent: "")
        picker.target = self
        menu.addItem(picker)

        let prefs = NSMenuItem(title: "Settings…", action: #selector(menuOpenPrefs), keyEquivalent: ",")
        prefs.target = self
        menu.addItem(prefs)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Slab", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        // Attach the menu just for this click so left-click keeps opening
        // the popover.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuOpenPicker() { delegate?.menuBarDidRequestLayoutPicker() }
    @objc private func menuOpenPrefs() { delegate?.menuBarDidRequestPreferences() }
}

// MARK: - Popover content

struct MenuPopoverActions {
    var snap: (AnyLayoutTemplate, LayoutZone) -> Void
    var openPicker: () -> Void
    var restoreGroup: () -> Void
    var openSettings: () -> Void
    var grantAccess: () -> Void
    var quit: () -> Void
}

struct MenuPopoverView: View {
    let targetAppName: String?
    let targetAppIcon: NSImage?
    let hasRestorableGroup: Bool
    let isTrusted: Bool
    let actions: MenuPopoverActions

    @AppStorage("snapOnDragEnabled") private var snapOnDrag = true
    @State private var hovered: Target?

    private struct Target: Equatable {
        let layout: AnyLayoutTemplate
        let zone: LayoutZone
        static func == (a: Target, b: Target) -> Bool { a.layout.id == b.layout.id && a.zone.id == b.zone.id }
    }

    private var canQuickSnap: Bool { isTrusted && targetAppName != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if !isTrusted { accessBanner }
            quickSnap
            Divider().padding(.horizontal, 12)
            VStack(spacing: 1) {
                MenuRow(symbol: "square.grid.2x2", title: "Layout Picker…",
                        shortcut: HotkeyAction.openPicker.shortcutDescription,
                        action: actions.openPicker)
                MenuRow(symbol: "rectangle.3.group", title: "Restore Snap Group",
                        shortcut: HotkeyAction.restoreGroup.shortcutDescription,
                        isEnabled: hasRestorableGroup,
                        action: actions.restoreGroup)
                MenuRow(symbol: "gearshape", title: "Settings…", shortcut: "⌘,",
                        action: actions.openSettings)
                    .keyboardShortcut(",", modifiers: .command)
            }
            .padding(6)
            Divider().padding(.horizontal, 12)
            MenuRow(symbol: "power", title: "Quit Slab", shortcut: "⌘Q", action: actions.quit)
                .keyboardShortcut("q", modifiers: .command)
                .padding(6)
        }
        .frame(width: 304)
    }

    private var header: some View {
        HStack(spacing: 10) {
            SlabMark(size: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text("Slab")
                    .font(Theme.Typeface.title)
                Text(snapOnDrag ? "Snap by dragging is on" : "Snap by dragging is off")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Snap by dragging", isOn: $snapOnDrag)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    private var accessBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
            Text("Slab needs Accessibility access to move windows.")
                .font(Theme.Typeface.caption)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button("Open", action: actions.grantAccess)
                .controlSize(.small)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private var quickSnap: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Eyebrow(text: "Snap")
                if let name = targetAppName {
                    AppIconView(icon: targetAppIcon, size: 14)
                    Text(name)
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                ForEach(flyoutLayouts) { layout in
                    quickSnapCard(layout)
                }
            }
            .disabled(!canQuickSnap)
            .opacity(canQuickSnap ? 1 : 0.45)

            Text(hint)
                .font(Theme.Typeface.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .animation(nil, value: hovered)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .animation(Theme.Motion.hover, value: hovered)
    }

    private func quickSnapCard(_ layout: AnyLayoutTemplate) -> some View {
        let hoveredZone = hovered?.layout.id == layout.id ? hovered?.zone.id : nil
        return LayoutGlyph(zones: layout.zones, highlightedZone: hoveredZone, isActive: hoveredZone != nil) { zone, _ in
            Color.clear
                .contentShape(Rectangle())
                .onHover { inside in setHover(Target(layout: layout, zone: zone), inside: inside) }
                .onTapGesture { actions.snap(layout, zone) }
        }
        .aspectRatio(16.0 / 10.0, contentMode: .fit)
        // 5 pt padding around 4 pt zones → 9 pt card radius.
        .padding(5)
        .cardSurface(highlighted: hoveredZone != nil, radius: 9)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(layout.name)
    }

    /// Moving from one zone to the next can deliver the new zone's "enter"
    /// before the old zone's "exit"; only clear if we're leaving the zone
    /// that's actually highlighted.
    private func setHover(_ target: Target, inside: Bool) {
        if inside {
            hovered = target
        } else if hovered == target {
            hovered = nil
        }
    }

    private var hint: String {
        if let hovered { return "\(hovered.zone.label) · \(hovered.layout.name)" }
        if !isTrusted { return "Turn on Accessibility access to snap." }
        if let name = targetAppName { return "Click a zone to snap \(name)'s window." }
        return "Open a window, then click a zone."
    }
}

/// A menu-style row: accent highlight with white text on hover, like a
/// native menu item.
private struct MenuRow: View {
    let symbol: String
    let title: String
    var shortcut: String?
    var isEnabled = true
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 18)
                    .foregroundStyle(hovering ? Color.white : Color.secondary)
                Text(title)
                    .font(Theme.Typeface.body)
                Spacer()
                if let shortcut {
                    Text(shortcut)
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(hovering ? Color.white.opacity(0.85) : Color.secondary)
                }
            }
            .foregroundStyle(hovering ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(hovering ? Color.accentColor : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
        .onHover { hovering = $0 && isEnabled }
    }
}
