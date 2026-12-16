import Cocoa
import SwiftUI

final class SnapAssistController {

    private let windowManager: WindowManager
    private var pickers: [SnapAssistPickerWindow] = []
    private var escMonitorGlobal: Any?
    private var escMonitorLocal: Any?
    private var clickMonitorGlobal: Any?
    private var clickMonitorLocal: Any?

    init(windowManager: WindowManager) {
        self.windowManager = windowManager
    }

    func begin(layout: AnyLayoutTemplate,
               filledZone: LayoutZone,
               filledWindow: WindowInfo,
               screen: NSScreen) {

        dismiss()

        let remaining = layout.zones.filter { $0.id != filledZone.id }
        guard !remaining.isEmpty else { return }

        let allWindows = windowManager.enumerateWindows()
        var occupiedIDs: Set<CGWindowID> = [filledWindow.id]

        for zone in remaining {
            let candidates = allWindows.filter { !occupiedIDs.contains($0.id) }
            guard !candidates.isEmpty else { continue }

            let picker = SnapAssistPickerWindow(
                layout: layout,
                zone: zone,
                screen: screen,
                candidates: candidates
            )
            picker.onPick = { [weak self, weak picker] chosen in
                guard let self = self, let picker = picker else { return }
                let frame = layout.quartzFrame(for: zone, on: screen)
                self.windowManager.snap(chosen, to: frame)
                occupiedIDs.insert(chosen.id)
                self.remove(picker)
            }
            picker.onSkip = { [weak self, weak picker] in
                guard let self = self, let picker = picker else { return }
                self.remove(picker)
            }
            picker.present()
            pickers.append(picker)
        }

        if !pickers.isEmpty {
            installDismissMonitors()
        }
    }

    func dismiss() {
        for p in pickers { p.dismiss() }
        pickers.removeAll()
        removeDismissMonitors()
    }

    private func remove(_ picker: SnapAssistPickerWindow) {
        picker.dismiss()
        pickers.removeAll { $0 === picker }
        if pickers.isEmpty { removeDismissMonitors() }
    }

    private func installDismissMonitors() {
        removeDismissMonitors()

        escMonitorLocal = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            if e.keyCode == 53 {
                DispatchQueue.main.async { self?.dismiss() }
                return nil
            }
            return e
        }
        escMonitorGlobal = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] e in
            if e.keyCode == 53 {
                DispatchQueue.main.async { self?.dismiss() }
            }
        }

        clickMonitorGlobal = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            DispatchQueue.main.async { self?.dismissIfClickOutside() }
        }
        clickMonitorLocal = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] e in
            DispatchQueue.main.async { self?.dismissIfClickOutside() }
            return e
        }
    }

    private func removeDismissMonitors() {
        for m in [escMonitorLocal, escMonitorGlobal, clickMonitorGlobal, clickMonitorLocal].compactMap({ $0 }) {
            NSEvent.removeMonitor(m)
        }
        escMonitorLocal = nil
        escMonitorGlobal = nil
        clickMonitorGlobal = nil
        clickMonitorLocal = nil
    }

    private func dismissIfClickOutside() {
        let mouse = NSEvent.mouseLocation
        for p in pickers where p.frame.contains(mouse) { return }
        dismiss()
    }
}

final class SnapAssistPickerWindow: NSPanel {

    let zoneID: String
    private let layout: AnyLayoutTemplate
    private let zone: LayoutZone
    private let screenRef: NSScreen
    private let candidates: [WindowInfo]
    private var isDismissing = false

    var onPick: ((WindowInfo) -> Void)?
    var onSkip: (() -> Void)?

    init(layout: AnyLayoutTemplate,
         zone: LayoutZone,
         screen: NSScreen,
         candidates: [WindowInfo]) {

        self.zoneID     = zone.id
        self.layout     = layout
        self.zone       = zone
        self.screenRef  = screen
        self.candidates = candidates

        let v = screen.visibleFrame
        let zoneRect = NSRect(
            x: v.minX + zone.unitRect.minX * v.width,
            y: v.minY + zone.unitRect.minY * v.height,
            width:  zone.unitRect.width  * v.width,
            height: zone.unitRect.height * v.height
        )

        // Sized to the zone it fills, within limits: big enough for a few
        // rows of tiles, never so big it hides the zone it's offering to fill.
        let margin: CGFloat = 24
        let w = min(max(zoneRect.width  - margin * 2, 260), 380)
        let h = min(max(zoneRect.height - margin * 2, 240), 420)
        let rect = NSRect(
            x: zoneRect.midX - w / 2,
            y: zoneRect.midY - h / 2,
            width: w, height: h
        )

        super.init(
            contentRect: rect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]

        let root = SnapAssistPickerView(
            layout: layout,
            zone: zone,
            candidates: candidates,
            onPick: { [weak self] win in self?.onPick?(win) },
            onSkip: { [weak self] in self?.onSkip?() }
        )
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        hosting.frame = NSRect(origin: .zero, size: rect.size)
        contentView = hosting
    }

    func present() {
        isDismissing = false
        PanelTransition.present(self)
    }

    func dismiss() {
        guard isVisible, !isDismissing else { return }
        isDismissing = true
        PanelTransition.dismiss(self, duration: 0.1, shouldOrderOut: { [weak self] in
            self?.isDismissing ?? false
        })
    }

    override var canBecomeKey: Bool { true }
}

// MARK: - Picker view

/// "Fill this zone": a glyph of the layout with the target zone lit, then a
/// grid of the other open windows as large, easy-to-hit tiles.
private struct SnapAssistPickerView: View {
    let layout: AnyLayoutTemplate
    let zone: LayoutZone
    let candidates: [WindowInfo]
    let onPick: (WindowInfo) -> Void
    let onSkip: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 100, maximum: 160), spacing: Theme.Space.s)]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.Space.m) {
                LayoutGlyph(zones: layout.zones, highlightedZone: zone.id, gap: 2, radius: 2.5)
                    .frame(width: 38, height: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Fill \(zone.label)")
                        .font(Theme.Typeface.title)
                    Text("Choose a window for this zone")
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                PanelCloseButton(help: "Skip this zone", action: onSkip)
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.top, Theme.Space.l)
            .padding(.bottom, Theme.Space.m)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: Theme.Space.s) {
                    ForEach(candidates) { win in
                        WindowTile(window: win) { onPick(win) }
                    }
                }
                .padding(.horizontal, Theme.Space.m)
                .padding(.bottom, Theme.Space.m)
            }

            HStack {
                KeyHint(keys: ["esc"], label: "Dismiss all")
                Spacer()
                Button("Skip", action: onSkip)
                    .buttonStyle(.plain)
                    .font(Theme.Typeface.label)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.vertical, Theme.Space.m)
            .background(Color.primary.opacity(0.03))
        }
        .glassPanel()
    }
}

/// One window to choose: big app icon, app name, window title.
private struct WindowTile: View {
    let window: WindowInfo
    let onSelect: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 5) {
                AppIconView(icon: window.appIcon, size: 40)
                    .shadow(color: .black.opacity(hovering ? 0.18 : 0.08), radius: hovering ? 5 : 2, y: 1)
                Text(window.appName)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.vertical, Theme.Space.m)
            .padding(.horizontal, Theme.Space.s)
            .frame(maxWidth: .infinity)
            .cardSurface(highlighted: hovering)
        }
        .buttonStyle(PressableStyle())
        .onHover { hovering = $0 }
        .animation(Theme.Motion.hover, value: hovering)
        .help(window.windowTitle.isEmpty ? window.appName : window.windowTitle)
        .accessibilityLabel("\(window.appName), \(subtitle)")
    }

    /// The window title, or a quiet placeholder so every tile is the same
    /// height and the grid stays even.
    private var subtitle: String {
        let title = window.windowTitle
        return title.isEmpty || title == window.appName ? "Window" : title
    }
}
