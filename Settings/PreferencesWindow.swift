import Cocoa
import SwiftUI

/// Settings window: a full-height translucent sidebar under the traffic
/// lights, content on the right, the way System Settings is laid out.
final class PreferencesWindow: NSWindow {

    static let size = NSSize(width: 780, height: 560)

    init(pane: SettingsPane = .general) {
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        title = "Slab Settings"
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        isReleasedWhenClosed = false

        let hosting = NSHostingView(rootView: PreferencesView(initialPane: pane))
        hosting.sizingOptions = []
        contentView = hosting
        setContentSize(Self.size)
        center()
        setFrameAutosaveName("SlabSettings")
    }
}
