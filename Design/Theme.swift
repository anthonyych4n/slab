import SwiftUI
import AppKit

/// Slab's design tokens. Every floating panel, card, glyph and settings pane
/// pulls its radii, spacing, type and motion from here so the app reads as
/// one system instead of a collection of one-off views.
enum Theme {

    // MARK: Radius

    /// Radii are concentric: outer radius = inner radius + the padding between
    /// them. Change one and re-derive the others, or nested corners look pinched.
    enum Radius {
        /// Zones inside a layout glyph.
        static let zone: CGFloat = 4
        /// Cards and tiles inside a panel (zone 4 + 6 pt card padding).
        static let card: CGFloat = 10
        /// Floating panels (card 10 + 10 pt panel padding).
        static let panel: CGFloat = 20
        /// List rows, sidebar rows and small controls.
        static let row: CGFloat = 7
    }

    // MARK: Spacing

    enum Space {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 6
        static let m: CGFloat = 10
        static let l: CGFloat = 14
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 28
    }

    // MARK: Type

    enum Typeface {
        static let display = Font.system(size: 26, weight: .bold)
        static let paneTitle = Font.system(size: 20, weight: .bold)
        static let title = Font.system(size: 13, weight: .semibold)
        static let body = Font.system(size: 13)
        static let label = Font.system(size: 12, weight: .medium)
        static let caption = Font.system(size: 11)
        static let micro = Font.system(size: 10, weight: .medium)
        /// Small uppercase section labels ("SNAP FRONT WINDOW").
        static let eyebrow = Font.system(size: 10, weight: .semibold)
    }

    // MARK: Motion

    /// The motion vocabulary. These are the SwiftUI / Core Animation versions
    /// of what Motion, anime.js and Shifty give you on the web: springs for
    /// anything interactive (they retarget mid-flight when the user changes
    /// their mind), short eases for hover, and one decelerate curve for
    /// window entrances.
    enum Motion {
        /// Hover and highlight changes. These fire on every mouse move, so no
        /// spring and no stagger: fast, quiet, done.
        static let hover = Animation.easeOut(duration: 0.12)
        /// Selection and step changes. Nearly critically damped, so it settles
        /// without wobble and stays smooth when interrupted.
        static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.86)
        /// Bigger moves: layout morphs in the demo, step transitions.
        static let smooth = Animation.spring(response: 0.5, dampingFraction: 0.84)

        /// AppKit window entrances ("emphasized decelerate").
        static let decelerate = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
        /// AppKit window exits. Exits are shorter and softer than entrances.
        static let accelerate = CAMediaTimingFunction(controlPoints: 0.4, 0, 1, 1)

        /// System "Reduce motion". AppKit code checks this directly; SwiftUI
        /// views read `\.accessibilityReduceMotion`.
        static var reduceMotion: Bool {
            NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        }
    }
}

// MARK: - Visual effect

/// `NSVisualEffectView` for SwiftUI, with the corner rounding applied on the
/// layer so the blur is clipped exactly (SwiftUI clip shapes don't always mask
/// an AppKit-backed blur).
struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blending: NSVisualEffectView.BlendingMode = .behindWindow
    var cornerRadius: CGFloat = 0

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.state = .active
        view.wantsLayer = true
        apply(to: view)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        apply(to: view)
    }

    private func apply(to view: NSVisualEffectView) {
        view.material = material
        view.blendingMode = blending
        view.layer?.cornerRadius = cornerRadius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = cornerRadius > 0
    }
}

// MARK: - Glass panel

/// The surface every floating Slab panel sits on: blurred material, a dark
/// outer hairline for definition on light content, and a soft inner highlight
/// along the top edge so it reads as a lit sheet of glass.
struct GlassPanel: ViewModifier {
    var radius: CGFloat = Theme.Radius.panel
    var material: NSVisualEffectView.Material = .popover

    func body(content: Content) -> some View {
        content
            .background(VisualEffectBackground(material: material, cornerRadius: radius))
            .overlay(PanelEdge(radius: radius))
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

extension View {
    func glassPanel(radius: CGFloat = Theme.Radius.panel,
                    material: NSVisualEffectView.Material = .popover) -> some View {
        modifier(GlassPanel(radius: radius, material: material))
    }
}

/// Outer hairline + inner top highlight for glass surfaces.
struct PanelEdge: View {
    let radius: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.black.opacity(dark ? 0.55 : 0.10), lineWidth: 0.5)
            RoundedRectangle(cornerRadius: radius - 0.5, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(dark ? 0.16 : 0.65),
                                 Color.white.opacity(dark ? 0.03 : 0.12)],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .padding(0.5)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Cards

/// Background + border for a selectable card. Neutral at rest, accent-tinted
/// when highlighted. Shared by flyout cards, picker tiles and settings cards.
struct CardSurface: ViewModifier {
    var isHighlighted: Bool
    var radius: CGFloat = Theme.Radius.card

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(shape.fill(isHighlighted ? Color.accentColor.opacity(0.13) : Color.primary.opacity(0.045)))
            .overlay(
                shape.strokeBorder(
                    isHighlighted ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.07),
                    lineWidth: isHighlighted ? 1 : 0.5
                )
            )
    }
}

extension View {
    func cardSurface(highlighted: Bool, radius: CGFloat = Theme.Radius.card) -> some View {
        modifier(CardSurface(isHighlighted: highlighted, radius: radius))
    }
}

// MARK: - Buttons

/// Tactile press feedback: scale to 0.96 while held.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Round "x" used to close floating panels.
struct PanelCloseButton: View {
    var help: String = "Close"
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(hovering ? Color.primary : Color.secondary)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.primary.opacity(hovering ? 0.12 : 0.07)))
        }
        .buttonStyle(PressableStyle())
        .onHover { hovering = $0 }
        .animation(Theme.Motion.hover, value: hovering)
        .help(help)
        .accessibilityLabel(help)
    }
}

// MARK: - Key caps

/// A small keyboard key, for shortcut hints ("⌃⌥L", "esc", "1").
struct KeyCap: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 17)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.primary.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
            )
    }
}

/// Key caps followed by what they do: `[⏎] Choose`.
struct KeyHint: View {
    let keys: [String]
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { KeyCap(text: $0) }
            Text(label)
                .font(Theme.Typeface.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Labels

/// Uppercase section label.
struct Eyebrow: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(Theme.Typeface.eyebrow)
            .tracking(0.6)
            .foregroundStyle(.secondary)
    }
}

/// An app icon with a symbol fallback and a faint outline so light icons
/// don't dissolve into light surfaces.
struct AppIconView: View {
    let icon: NSImage?
    var size: CGFloat = 20

    var body: some View {
        Group {
            if let icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Image(systemName: "macwindow")
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.15)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
