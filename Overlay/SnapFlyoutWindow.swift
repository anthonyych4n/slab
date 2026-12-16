import Cocoa
import SwiftUI

final class SnapFlyoutWindow: NSPanel {

    /// Which screen edge the cursor crossed to open the flyout. The flyout
    /// anchors itself flush against this edge so the cursor can drag from the
    /// hot-zone into the flyout without traversing a dead gap.
    enum Anchor {
        case top, left, right
    }

    struct ZoneHit: Equatable {
        let layoutID: String
        let zoneID: String
        let layout: AnyLayoutTemplate
        let zone: LayoutZone

        static func == (lhs: ZoneHit, rhs: ZoneHit) -> Bool {
            lhs.layoutID == rhs.layoutID && lhs.zoneID == rhs.zoneID
        }
    }

    private let geometry: FlyoutGeometry
    private let model = FlyoutModel()

    init(layouts: [AnyLayoutTemplate] = flyoutLayouts) {
        self.geometry = FlyoutGeometry(layouts: layouts)
        let size = geometry.size

        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        backgroundColor = .clear
        isOpaque = false
        // Rely on the visual-effect view inside the container for the rounded
        // shape; the window shadow follows its alpha.
        hasShadow = true
        isReleasedWhenClosed = false
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .transient, .stationary, .fullScreenAuxiliary]
        contentView = SnapFlyoutContainerView(
            frame: NSRect(origin: .zero, size: size),
            geometry: geometry,
            model: model
        )

        // IMPORTANT: setting `isFloatingPanel = true` on an NSPanel silently
        // forces the window level to the "floating panel" level, which is
        // the same .floating level the snap preview uses — so even though
        // the flyout's z-order LOOKED correct on paper, both windows ended
        // up at the same level and the most-recently-ordered-front one
        // (the preview, shown after the flyout) won. Skip isFloatingPanel
        // entirely; set the level explicitly to .screenSaver (1000) as the
        // last assignment so nothing can demote it.
        //
        // .canBecomeKey is false anyway, so we don't gain anything from the
        // "floating panel" behavior in the first place.
        level = .screenSaver
    }

    /// Show the flyout anchored to the given screen edge.
    ///
    /// We pin one of the flyout's edges flush against the screen edge so
    /// there's no dead gap between the snap hot-zone and the chooser — the
    /// cursor can travel from the edge into the flyout in one continuous
    /// motion. On the perpendicular axis we center the flyout on the cursor
    /// (clamped to the visible frame) so it feels attached to the drag.
    ///
    /// `window` is the window being dragged; its app shows in the header.
    func show(on screen: NSScreen, anchor: Anchor, cursor: NSPoint, window: WindowInfo? = nil) {
        let sv = screen.visibleFrame
        let inset: CGFloat = 6
        var x: CGFloat = sv.midX - frame.width / 2
        var y: CGFloat = sv.maxY - frame.height - inset
        switch anchor {
        case .top:
            x = clamp(cursor.x - frame.width / 2, sv.minX + inset, sv.maxX - frame.width - inset)
            y = sv.maxY - frame.height - inset
        case .left:
            x = sv.minX + inset
            y = clamp(cursor.y - frame.height / 2, sv.minY + inset, sv.maxY - frame.height - inset)
        case .right:
            x = sv.maxX - frame.width - inset
            y = clamp(cursor.y - frame.height / 2, sv.minY + inset, sv.maxY - frame.height - inset)
        }
        setFrameOrigin(NSPoint(x: x, y: y))

        if model.appName != window?.appName {
            model.appName = window?.appName
            model.appIcon = window?.appIcon
        }

        if isVisible {
            // Always reassert front order — the preview may have been ordered
            // front more recently, and within the same Space the window server
            // can re-sort siblings even across levels in edge cases.
            orderFrontRegardless()
        } else {
            PanelTransition.present(self, duration: 0.16)
        }
    }

    /// Hidden instantly, not faded: it's dismissed at the moment of the drop,
    /// and a lingering flyout would sit on top of the window that just snapped.
    func hide() {
        guard isVisible else { return }
        model.hovered = nil
        orderOut(nil)
        alphaValue = 1
    }

    func zoneAt(screenPoint: NSPoint) -> ZoneHit? {
        guard isVisible, frame.contains(screenPoint) else { return nil }
        // AppKit window space is Y-up; the geometry is Y-down like SwiftUI.
        let local = CGPoint(
            x: screenPoint.x - frame.origin.x,
            y: frame.height - (screenPoint.y - frame.origin.y)
        )
        guard let hit = geometry.hit(at: local) else { return nil }
        return ZoneHit(layoutID: hit.layout.id, zoneID: hit.zone.id, layout: hit.layout, zone: hit.zone)
    }

    func updateHover(screenPoint: NSPoint) {
        guard isVisible else { return }
        let hit = zoneAt(screenPoint: screenPoint)
        if hit != model.hovered { model.hovered = hit }
    }

    func containsScreenPoint(_ point: NSPoint) -> Bool {
        return isVisible && frame.contains(point)
    }

    /// Sticky hit test — `containsScreenPoint` with a 24 px outward margin.
    /// Used by the snap detector to decide whether to keep the flyout alive:
    /// brief cursor jitter at the edge of the flyout (or in the corridor
    /// between the snap hot-zone and the flyout) shouldn't dismiss the chooser.
    /// This is the macOS analog of Windows 11's "safe triangle" corridor.
    func containsScreenPointSticky(_ point: NSPoint) -> Bool {
        guard isVisible else { return false }
        return frame.insetBy(dx: -24, dy: -24).contains(point)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        max(lo, min(hi, v))
    }
}

// MARK: - Geometry

/// Card and zone positions for the flyout, in a Y-down space with the origin
/// at the flyout's top-left. The SwiftUI view draws from these rects and the
/// window hit-tests against the same rects.
struct FlyoutGeometry {
    static let columns = 3
    static let cardSize = CGSize(width: 120, height: 80)
    /// Card padding around the glyph. Card radius (10) = zone radius (4) + 6.
    static let cardPadding: CGFloat = 6
    static let spacing: CGFloat = 6
    /// Panel padding. Panel radius (20) = card radius (10) + 10.
    static let inset: CGFloat = 10
    static let header: CGFloat = 36

    let layouts: [AnyLayoutTemplate]

    var rows: Int {
        max(1, Int(ceil(Double(layouts.count) / Double(Self.columns))))
    }

    var size: CGSize {
        let cols = CGFloat(Self.columns)
        let rows = CGFloat(self.rows)
        return CGSize(
            width: Self.inset * 2 + cols * Self.cardSize.width + (cols - 1) * Self.spacing,
            height: Self.header + rows * Self.cardSize.height + (rows - 1) * Self.spacing + Self.inset
        )
    }

    func cardFrame(at index: Int) -> CGRect {
        let row = index / Self.columns
        let col = index % Self.columns
        return CGRect(
            x: Self.inset + CGFloat(col) * (Self.cardSize.width + Self.spacing),
            y: Self.header + CGFloat(row) * (Self.cardSize.height + Self.spacing),
            width: Self.cardSize.width,
            height: Self.cardSize.height
        )
    }

    func glyphFrame(at index: Int) -> CGRect {
        cardFrame(at: index).insetBy(dx: Self.cardPadding, dy: Self.cardPadding)
    }

    /// Hit rect for a zone: its full share of the glyph with no gap inset, so
    /// the cursor never falls into a dead gutter between zones.
    func zoneFrame(at index: Int, zone: LayoutZone) -> CGRect {
        let glyph = glyphFrame(at: index)
        return LayoutGlyphMetrics.frame(for: zone.unitRect, in: glyph.size)
            .offsetBy(dx: glyph.minX, dy: glyph.minY)
    }

    func hit(at point: CGPoint) -> (layout: AnyLayoutTemplate, zone: LayoutZone)? {
        for (index, layout) in layouts.enumerated() where cardFrame(at: index).contains(point) {
            if let zone = layout.zones.first(where: { zoneFrame(at: index, zone: $0).contains(point) }) {
                return (layout, zone)
            }
            // Over the card's padding: default to the nearest zone in that
            // card so small zones stay easy to hit.
            let nearest = layout.zones.min { a, b in
                zoneFrame(at: index, zone: a).distanceFromCenter(to: point)
                    < zoneFrame(at: index, zone: b).distanceFromCenter(to: point)
            }
            if let nearest { return (layout, nearest) }
        }
        return nil
    }
}

private extension CGRect {
    func distanceFromCenter(to point: CGPoint) -> CGFloat {
        hypot(midX - point.x, midY - point.y)
    }
}

// MARK: - Model

/// State the flyout draws from. Hover comes from the snap detector (the panel
/// ignores mouse events because the cursor is busy dragging another app's
/// window), so it's pushed in rather than tracked by SwiftUI.
final class FlyoutModel: ObservableObject {
    @Published var hovered: SnapFlyoutWindow.ZoneHit?
    @Published var appName: String?
    @Published var appIcon: NSImage?
}

// MARK: - Container

/// Three layers, bottom-up: a solid backing, the blur, and the SwiftUI
/// content. AppKit draws subviews in insertion order, so the order of the
/// `addSubview` calls IS the z order.
final class SnapFlyoutContainerView: NSView {

    /// Solid backing view drawn BEHIND the visual-effect view. Two jobs:
    ///   1. Gives the `.withinWindow` blur something concrete to composite
    ///      against. Without it, the material can render as effectively
    ///      transparent and the preview window underneath shows through —
    ///      which is what looked like a "z-order bug" even though the
    ///      flyout's NSWindow level is correctly above the preview.
    ///   2. Ensures the flyout is opaque at the framebuffer level, no
    ///      ambiguity about what sits on top of what.
    private let opaqueBackground: NSView = {
        let v = NSView()
        v.wantsLayer = true
        v.layer?.cornerRadius = Theme.Radius.panel
        v.layer?.cornerCurve = .continuous
        v.layer?.masksToBounds = true
        v.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        return v
    }()

    /// `.menu` material matches the system's own snap menus. `.withinWindow`
    /// blends with the opaque backing view instead of the screen framebuffer,
    /// so the snap preview window cannot bleed through.
    private let blurView: NSVisualEffectView = {
        let v = NSVisualEffectView()
        v.material = .menu
        v.blendingMode = .withinWindow
        v.state = .active
        v.wantsLayer = true
        v.layer?.cornerRadius = Theme.Radius.panel
        v.layer?.cornerCurve = .continuous
        v.layer?.masksToBounds = true
        return v
    }()

    init(frame: NSRect, geometry: FlyoutGeometry, model: FlyoutModel) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        let hosting = NSHostingView(rootView: SnapFlyoutContent(geometry: geometry, model: model))
        // The window is sized from the geometry; don't let SwiftUI's ideal
        // size feed back into the window frame.
        hosting.sizingOptions = []

        for view in [opaqueBackground, blurView, hosting] as [NSView] {
            addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                view.leadingAnchor.constraint(equalTo: leadingAnchor),
                view.trailingAnchor.constraint(equalTo: trailingAnchor),
                view.topAnchor.constraint(equalTo: topAnchor),
                view.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        // CGColors don't follow appearance changes on their own.
        effectiveAppearance.performAsCurrentDrawingAppearance {
            opaqueBackground.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        }
    }
}

// MARK: - Content

struct SnapFlyoutContent: View {
    let geometry: FlyoutGeometry
    @ObservedObject var model: FlyoutModel

    var body: some View {
        ZStack(alignment: .topLeading) {
            header
                .frame(width: geometry.size.width - FlyoutGeometry.inset * 2 - 4,
                       height: FlyoutGeometry.header)
                .offset(x: FlyoutGeometry.inset + 2)

            ForEach(Array(geometry.layouts.enumerated()), id: \.element.id) { index, layout in
                let card = geometry.cardFrame(at: index)
                FlyoutCard(
                    layout: layout,
                    hoveredZone: model.hovered?.layoutID == layout.id ? model.hovered?.zoneID : nil
                )
                .frame(width: card.width, height: card.height)
                .offset(x: card.minX, y: card.minY)
            }
        }
        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        .overlay(PanelEdge(radius: Theme.Radius.panel))
        .animation(Theme.Motion.hover, value: model.hovered)
    }

    /// Title on the left. On the right: what you're about to do ("Left ·
    /// Left | Right") while hovering a zone, otherwise the dragged app.
    private var header: some View {
        HStack(spacing: 8) {
            Text("Snap Layouts")
                .font(Theme.Typeface.title)
            Spacer(minLength: 8)
            Group {
                if let hit = model.hovered {
                    HStack(spacing: 4) {
                        Text(hit.zone.label)
                            .font(Theme.Typeface.label)
                            .foregroundStyle(Color.accentColor)
                        Text("·").foregroundStyle(.tertiary)
                        Text(hit.layout.name)
                            .font(Theme.Typeface.caption)
                            .foregroundStyle(.secondary)
                    }
                    .id("hit-\(hit.layoutID)-\(hit.zoneID)")
                } else if let name = model.appName {
                    HStack(spacing: 5) {
                        AppIconView(icon: model.appIcon, size: 15)
                        Text(name)
                            .font(Theme.Typeface.caption)
                            .foregroundStyle(.secondary)
                    }
                    .id("app")
                } else {
                    Text("Drop on a zone")
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(.secondary)
                        .id("hint")
                }
            }
            .lineLimit(1)
            .transition(.opacity)
        }
    }
}

private struct FlyoutCard: View {
    let layout: AnyLayoutTemplate
    let hoveredZone: String?

    var body: some View {
        LayoutGlyph(zones: layout.zones, highlightedZone: hoveredZone, isActive: hoveredZone != nil)
            .padding(FlyoutGeometry.cardPadding)
            .cardSurface(highlighted: hoveredZone != nil)
    }
}
