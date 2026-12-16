import SwiftUI

/// The one way Slab draws a layout in miniature. Used by the flyout, the
/// layout picker, Snap Assist, the menu bar popover, Settings and the editor,
/// so a layout looks the same everywhere you meet it.
///
/// Zones are laid out from their `unitRect` (Y-up, 0–1) inside whatever size
/// the glyph is given. An optional `zoneContent` closure draws on top of each
/// zone (app icons in the picker, hit targets in the popover).
struct LayoutGlyph<ZoneContent: View>: View {
    let zones: [LayoutZone]
    /// Zone that's being pointed at; drawn solid accent.
    var highlightedZone: String?
    /// The whole layout is being considered (e.g. its card is hovered).
    var isActive: Bool = false
    /// Zones that already have something in them (picker assignments).
    var filledZones: Set<String> = []
    var gap: CGFloat = 3
    var radius: CGFloat = Theme.Radius.zone
    @ViewBuilder var zoneContent: (LayoutZone, CGRect) -> ZoneContent

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(zones) { zone in
                    let tile = LayoutGlyphMetrics.tile(for: zone.unitRect, in: geo.size, gap: gap)
                    ZoneTile(state: state(for: zone), radius: radius)
                        .overlay(zoneContent(zone, tile))
                        .frame(width: tile.width, height: tile.height)
                        .offset(x: tile.minX, y: tile.minY)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(zones.count)-zone layout")
    }

    private func state(for zone: LayoutZone) -> ZoneTile.State {
        if zone.id == highlightedZone { return .highlighted }
        if filledZones.contains(zone.id) { return .filled }
        return isActive ? .considered : .idle
    }
}

extension LayoutGlyph where ZoneContent == EmptyView {
    init(zones: [LayoutZone],
         highlightedZone: String? = nil,
         isActive: Bool = false,
         filledZones: Set<String> = [],
         gap: CGFloat = 3,
         radius: CGFloat = Theme.Radius.zone) {
        self.init(zones: zones,
                  highlightedZone: highlightedZone,
                  isActive: isActive,
                  filledZones: filledZones,
                  gap: gap,
                  radius: radius) { _, _ in EmptyView() }
    }
}

/// Geometry shared by the glyph's drawing and by AppKit hit-testing (the
/// flyout), so what you see and what you hit can never drift apart.
enum LayoutGlyphMetrics {
    /// A zone's frame in a Y-down space of the given size. `unitRect` is Y-up
    /// (0 = bottom of the screen), so the top of the unit rect maps to y = 0.
    static func frame(for unit: CGRect, in size: CGSize) -> CGRect {
        CGRect(x: unit.minX * size.width,
               y: (1 - unit.maxY) * size.height,
               width: unit.width * size.width,
               height: unit.height * size.height)
    }

    /// The drawn tile: the zone frame inset by half the gap on every side.
    /// Computed by hand rather than with `insetBy`, which turns a too-small
    /// rect into `.null` (an infinite origin) instead of an empty one.
    static func tile(for unit: CGRect, in size: CGSize, gap: CGFloat) -> CGRect {
        let f = frame(for: unit, in: size)
        let half = gap / 2
        return CGRect(x: f.minX + half,
                      y: f.minY + half,
                      width: max(0, f.width - gap),
                      height: max(0, f.height - gap))
    }
}

/// One zone of a glyph.
struct ZoneTile: View {
    enum State { case idle, considered, filled, highlighted }

    let state: State
    var radius: CGFloat = Theme.Radius.zone

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape
            .fill(fill)
            .overlay(shape.strokeBorder(stroke, lineWidth: 0.5))
            .overlay(
                // A soft sheen on the highlighted zone so it reads as lit,
                // not just recolored.
                shape.fill(
                    LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0)],
                                   startPoint: .top, endPoint: .center)
                )
                .opacity(state == .highlighted ? 1 : 0)
            )
    }

    private var fill: Color {
        switch state {
        case .idle:        return Color.primary.opacity(0.13)
        case .considered:  return Color.accentColor.opacity(0.24)
        case .filled:      return Color.accentColor.opacity(0.30)
        case .highlighted: return Color.accentColor
        }
    }

    private var stroke: Color {
        switch state {
        case .idle:        return Color.primary.opacity(0.08)
        case .considered:  return Color.accentColor.opacity(0.35)
        case .filled:      return Color.accentColor.opacity(0.55)
        case .highlighted: return Color.white.opacity(0.30)
        }
    }
}

/// A screen-shaped glyph with one region highlighted. Used where an action
/// targets a region rather than a layout (shortcut rows in Settings).
struct RegionGlyph: View {
    let unitRect: CGRect

    var body: some View {
        GeometryReader { geo in
            let tile = LayoutGlyphMetrics.tile(for: unitRect, in: geo.size, gap: 3)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.primary.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
                    )
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color.accentColor)
                    .frame(width: tile.width, height: tile.height)
                    .offset(x: tile.minX, y: tile.minY)
            }
        }
        .accessibilityHidden(true)
    }
}
