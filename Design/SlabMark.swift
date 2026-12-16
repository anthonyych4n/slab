import SwiftUI
import AppKit

/// Slab's mark: a screen split into one tall slab and two stacked ones (the
/// "Main + 2" layout). Same shape as the ASCII mark on the project page.
struct SlabMark: View {
    var size: CGFloat = 28

    var body: some View {
        let outer = size * 0.26
        let pad = size * 0.16
        let gap = size * 0.07
        let inner = max(1, outer - pad)   // concentric with the tile
        let content = size - pad * 2
        let mainW = (content - gap) * 0.58
        let sideW = content - gap - mainW
        let sideH = (content - gap) / 2

        ZStack {
            RoundedRectangle(cornerRadius: outer, style: .continuous)
                .fill(
                    LinearGradient(colors: [Color.accentColor.opacity(0.95), Color.accentColor.opacity(0.72)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: outer, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: max(0.5, size / 56))
                )

            HStack(spacing: gap) {
                RoundedRectangle(cornerRadius: inner, style: .continuous)
                    .fill(Color.white)
                    .frame(width: mainW, height: content)
                VStack(spacing: gap) {
                    RoundedRectangle(cornerRadius: inner, style: .continuous)
                        .fill(Color.white.opacity(0.78))
                    RoundedRectangle(cornerRadius: inner, style: .continuous)
                        .fill(Color.white.opacity(0.58))
                }
                .frame(width: sideW, height: sideH * 2 + gap)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: Color.accentColor.opacity(0.25), radius: size * 0.12, y: size * 0.04)
        .accessibilityLabel("Slab")
    }
}

extension SlabMark {
    /// Template image for the menu bar: an outlined screen holding the three
    /// slabs. Drawn in code so it stays crisp at every scale and tints with
    /// the menu bar automatically.
    static func menuBarImage() -> NSImage {
        let size = NSSize(width: 19, height: 14)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.black.set()

            let frame = NSRect(x: 1, y: 1, width: 17, height: 12)
            let outline = NSBezierPath(roundedRect: frame, xRadius: 3.2, yRadius: 3.2)
            outline.lineWidth = 1.4
            outline.stroke()

            // Filled main slab (left ~58%).
            let main = NSRect(x: 3, y: 3, width: 7.6, height: 8)
            NSBezierPath(roundedRect: main, xRadius: 1.4, yRadius: 1.4).fill()

            // Two stacked side slabs.
            let side = NSRect(x: 12, y: 3, width: 4, height: 8)
            let top = NSRect(x: side.minX, y: side.midY + 0.6, width: side.width, height: side.height / 2 - 0.6)
            let bottom = NSRect(x: side.minX, y: side.minY, width: side.width, height: side.height / 2 - 0.6)
            for r in [top, bottom] {
                NSBezierPath(roundedRect: r, xRadius: 1.1, yRadius: 1.1).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Slab"
        return image
    }
}
