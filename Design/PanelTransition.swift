import AppKit

/// Entrance and exit for Slab's borderless panels: a quick fade plus a slight
/// scale-up from 97%, so panels arrive instead of popping. Reduce Motion drops
/// the scale and keeps the fade.
enum PanelTransition {

    static func present(_ window: NSWindow, duration: TimeInterval = 0.18) {
        window.alphaValue = 0
        window.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = duration * 0.75
            ctx.timingFunction = Theme.Motion.decelerate
            window.animator().alphaValue = 1
        }

        guard !Theme.Motion.reduceMotion, let view = window.contentView else { return }
        view.wantsLayer = true
        guard let layer = view.layer else { return }

        // Scale about the view's center. The transform pivots on the layer's
        // anchor point, which AppKit may put at a corner, so translate to the
        // center, scale, and translate back.
        let b = view.bounds
        let pivotX = b.midX - layer.anchorPoint.x * b.width
        let pivotY = b.midY - layer.anchorPoint.y * b.height
        var from = CATransform3DMakeTranslation(pivotX, pivotY, 0)
        from = CATransform3DScale(from, 0.97, 0.97, 1)
        from = CATransform3DTranslate(from, -pivotX, -pivotY, 0)

        // Added as an animation only, never written to the model value, so
        // AppKit's own layout of the layer is untouched.
        let anim = CABasicAnimation(keyPath: "transform")
        anim.fromValue = NSValue(caTransform3D: from)
        anim.toValue = NSValue(caTransform3D: CATransform3DIdentity)
        anim.duration = duration
        anim.timingFunction = Theme.Motion.decelerate
        layer.add(anim, forKey: "slab.present")
    }

    /// Fade out, then order out. `shouldOrderOut` is asked when the fade ends,
    /// so a panel that was presented again mid-fade isn't hidden by a stale
    /// completion.
    static func dismiss(_ window: NSWindow,
                        duration: TimeInterval = 0.12,
                        shouldOrderOut: @escaping () -> Bool = { true },
                        completion: (() -> Void)? = nil) {
        guard window.isVisible else { completion?(); return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = Theme.Motion.accelerate
            window.animator().alphaValue = 0
        }, completionHandler: {
            if shouldOrderOut() {
                window.orderOut(nil)
                window.alphaValue = 1
            }
            completion?()
        })
    }
}
