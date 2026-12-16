import Cocoa
import SwiftUI

final class SnapPreviewWindow: NSWindow {

    /// Gap between the zone and the drawn preview, so it reads as a slab
    /// floating over the screen rather than a box glued to its edges. The
    /// window itself still lands on the exact zone.
    private static let inset: CGFloat = 6

    private let content = PreviewContentView()

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        // Explicit floating level — the flyout sits at .screenSaver, far
        // above this, so when both are on screen the chooser always wins.
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .stationary]
        hasShadow = false
        isReleasedWhenClosed = false

        contentView = content
    }

    /// Show the preview at the given AppKit-coordinate frame. `window` is the
    /// window being dragged; its icon and name sit in the middle of the zone.
    func show(at appKitFrame: CGRect, animated: Bool = true, window: WindowInfo? = nil) {
        let target = appKitFrame.insetBy(dx: Self.inset, dy: Self.inset)
        content.setBadge(icon: window?.appIcon, name: window?.appName)

        if isVisible && animated {
            // Moving between zones: glide, don't jump. The decelerate curve
            // starts fast and settles softly, close to a damped spring.
            guard frame != target else { return }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = Theme.Motion.reduceMotion ? 0 : 0.22
                ctx.timingFunction = Theme.Motion.decelerate
                ctx.allowsImplicitAnimation = true
                animator().setFrame(target, display: true)
            }
        } else {
            // Appearing: start slightly smaller and grow into place, which
            // reinforces the "this is where it will land" reading.
            let grow: CGFloat = Theme.Motion.reduceMotion ? 0 : 14
            setFrame(target.insetBy(dx: grow, dy: grow), display: false)
            alphaValue = 0
            orderFront(nil)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.2
                ctx.timingFunction = Theme.Motion.decelerate
                ctx.allowsImplicitAnimation = true
                animator().alphaValue = 1
                animator().setFrame(target, display: true)
            }
        }
    }

    func hide() {
        guard isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            ctx.timingFunction = Theme.Motion.accelerate
            animator().alphaValue = 0
        }, completionHandler: {
            self.orderOut(nil)
            self.alphaValue = 1
        })
    }
}

/// Frosted-glass preview surface: blurred material, a whisper of accent tint,
/// an accent outline with a faint glow, a light inner edge, and the dragged
/// app's badge in the middle.
private final class PreviewContentView: NSView {

    private static let radius: CGFloat = 14

    private let blur: NSVisualEffectView = {
        let v = NSVisualEffectView()
        // .menu is the lightest material; close to the system's own
        // window-tile preview, which is the feel we're after.
        v.material = .menu
        v.blendingMode = .behindWindow
        v.state = .active
        v.wantsLayer = true
        v.layer?.cornerRadius = PreviewContentView.radius
        v.layer?.cornerCurve = .continuous
        v.layer?.masksToBounds = true
        return v
    }()

    private let tintLayer = CALayer()
    private let innerEdgeLayer = CALayer()
    private let borderLayer = CALayer()
    private let badgeModel = PreviewBadgeModel()
    private lazy var badge = NSHostingView(rootView: PreviewBadge(model: badgeModel))

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    func setBadge(icon: NSImage?, name: String?) {
        guard badgeModel.name != name else { return }
        badgeModel.icon = icon
        badgeModel.name = name
    }

    private func setup() {
        wantsLayer = true
        layer?.masksToBounds = false

        // Shadow lives on the host view (outside the blur's clipped layer) so
        // it can extend beyond the rounded corners. Accent-tinted so the
        // preview glows a little instead of casting a grey smudge.
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 18
        shadow.shadowOffset = NSSize(width: 0, height: -2)
        shadow.shadowColor = NSColor.controlAccentColor.withAlphaComponent(0.28)
        self.shadow = shadow

        addSubview(blur)
        blur.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            blur.leadingAnchor.constraint(equalTo: leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: trailingAnchor),
            blur.topAnchor.constraint(equalTo: topAnchor),
            blur.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        for l in [tintLayer, innerEdgeLayer, borderLayer] {
            l.cornerRadius = Self.radius
            l.cornerCurve = .continuous
            blur.layer?.addSublayer(l)
        }
        innerEdgeLayer.borderWidth = 1
        borderLayer.borderWidth = 2
        applyColors()

        badge.sizingOptions = []
        addSubview(badge)
        badge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            badge.centerXAnchor.constraint(equalTo: centerXAnchor),
            badge.centerYAnchor.constraint(equalTo: centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 220),
            badge.heightAnchor.constraint(equalToConstant: 110),
        ])
    }

    private func applyColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            // Whisper-quiet accent wash — the outline reads first, the fill is
            // barely there. Over-tinting is the #1 thing that makes utilities
            // like this look third-party.
            tintLayer.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.07).cgColor
            borderLayer.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.9).cgColor
            innerEdgeLayer.borderColor = NSColor.white.withAlphaComponent(0.35).cgColor
        }
    }

    override func layout() {
        super.layout()
        // Avoid implicit animation on these layers — the host window already
        // animates the frame, and double-animation looks rubbery.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tintLayer.frame = blur.bounds
        borderLayer.frame = blur.bounds
        innerEdgeLayer.frame = blur.bounds.insetBy(dx: 2, dy: 2)
        innerEdgeLayer.cornerRadius = Self.radius - 2
        CATransaction.commit()

        // The badge only fits comfortably in zones of a reasonable size.
        badge.isHidden = bounds.width < 240 || bounds.height < 150
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }
}

private final class PreviewBadgeModel: ObservableObject {
    @Published var icon: NSImage?
    @Published var name: String?
}

private struct PreviewBadge: View {
    @ObservedObject var model: PreviewBadgeModel

    var body: some View {
        if let name = model.name {
            VStack(spacing: 8) {
                AppIconView(icon: model.icon, size: 56)
                    .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
                Text(name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.regularMaterial))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
