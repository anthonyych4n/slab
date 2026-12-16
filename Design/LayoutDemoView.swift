import SwiftUI

/// A self-playing demo of what Slab does: three windows on a little screen
/// snap from one layout to the next. Each move is choreographed like a
/// timeline: a glass preview appears where the lead window will land, then
/// all three windows spring into place, then the preview fades. Native
/// SwiftUI springs, so there's no animation asset to ship.
struct LayoutDemoView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sceneIndex = 0
    @State private var ghost: CGRect?

    /// Window frames per scene as Y-down unit rects (x, y, w, h).
    private static let scenes: [[CGRect]] = [
        // Messy desktop
        [CGRect(x: 0.07, y: 0.14, width: 0.50, height: 0.58),
         CGRect(x: 0.34, y: 0.30, width: 0.48, height: 0.52),
         CGRect(x: 0.56, y: 0.10, width: 0.36, height: 0.44)],
        // Main + 2
        [CGRect(x: 0, y: 0, width: 0.6, height: 1),
         CGRect(x: 0.6, y: 0, width: 0.4, height: 0.5),
         CGRect(x: 0.6, y: 0.5, width: 0.4, height: 0.5)],
        // Three columns
        [CGRect(x: 0, y: 0, width: 1.0 / 3, height: 1),
         CGRect(x: 1.0 / 3, y: 0, width: 1.0 / 3, height: 1),
         CGRect(x: 2.0 / 3, y: 0, width: 1.0 / 3, height: 1)],
        // Top + two below
        [CGRect(x: 0, y: 0, width: 1, height: 0.55),
         CGRect(x: 0, y: 0.55, width: 0.5, height: 0.45),
         CGRect(x: 0.5, y: 0.55, width: 0.5, height: 0.45)],
    ]
    private static let loop = [1, 2, 3]

    private static let windowTints: [Color] = [
        Color(red: 0.35, green: 0.55, blue: 1.00),
        Color(red: 1.00, green: 0.58, blue: 0.30),
        Color(red: 0.30, green: 0.78, blue: 0.55),
    ]

    var body: some View {
        GeometryReader { geo in
            let menuBar: CGFloat = max(6, geo.size.height * 0.05)
            let desk = CGRect(x: 0, y: menuBar, width: geo.size.width, height: geo.size.height - menuBar)
            let inset = max(2, geo.size.width * 0.008)

            ZStack(alignment: .topLeading) {
                wallpaper
                Rectangle()
                    .fill(Color.white.opacity(0.28))
                    .frame(height: menuBar)

                if let ghost {
                    let r = frame(ghost, in: desk, inset: inset)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.accentColor.opacity(0.22))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5)
                        )
                        .frame(width: r.width, height: r.height)
                        .offset(x: r.minX, y: r.minY)
                        .transition(.opacity)
                }

                ForEach(0..<3, id: \.self) { i in
                    let r = frame(Self.scenes[sceneIndex][i], in: desk, inset: inset)
                    MockWindow(tint: Self.windowTints[i], scale: geo.size.width / 440)
                        .frame(width: r.width, height: r.height)
                        .offset(x: r.minX, y: r.minY)
                        .zIndex(Double(i == 0 ? 3 : 2 - i))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5)
            )
        }
        .aspectRatio(16.0 / 10.0, contentMode: .fit)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Animation of windows snapping into layouts")
    }

    private var wallpaper: some View {
        LinearGradient(
            colors: [Color(red: 0.33, green: 0.40, blue: 0.93),
                     Color(red: 0.62, green: 0.42, blue: 0.92),
                     Color(red: 0.98, green: 0.60, blue: 0.62)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    private func frame(_ unit: CGRect, in desk: CGRect, inset: CGFloat) -> CGRect {
        CGRect(x: desk.minX + unit.minX * desk.width + inset,
               y: desk.minY + unit.minY * desk.height + inset,
               width: max(0, unit.width * desk.width - inset * 2),
               height: max(0, unit.height * desk.height - inset * 2))
    }

    /// The timeline. Runs until the view disappears (`.task` cancels it).
    private func play() async {
        guard !reduceMotion else {
            sceneIndex = 1
            return
        }
        try? await Task.sleep(nanoseconds: 900_000_000)
        var step = 0
        while !Task.isCancelled {
            let next = Self.loop[step % Self.loop.count]

            withAnimation(.easeOut(duration: 0.18)) { ghost = Self.scenes[next][0] }
            try? await Task.sleep(nanoseconds: 380_000_000)

            withAnimation(Theme.Motion.smooth) { sceneIndex = next }
            try? await Task.sleep(nanoseconds: 260_000_000)

            withAnimation(.easeOut(duration: 0.25)) { ghost = nil }
            try? await Task.sleep(nanoseconds: 1_700_000_000)
            step += 1
        }
    }
}

/// A tiny window: title bar with traffic lights, a tinted toolbar stripe and
/// a few lines of "content".
private struct MockWindow: View {
    let tint: Color
    let scale: CGFloat

    var body: some View {
        let radius = 5 * scale
        let bar = max(7, 11 * scale)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 2.5 * scale) {
                ForEach([Color(red: 1, green: 0.37, blue: 0.34),
                         Color(red: 1, green: 0.74, blue: 0.18),
                         Color(red: 0.16, green: 0.78, blue: 0.25)], id: \.self) { c in
                    Circle().fill(c).frame(width: 3.2 * scale, height: 3.2 * scale)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4 * scale)
            .frame(height: bar)
            .background(tint.opacity(0.16))

            VStack(alignment: .leading, spacing: 3.5 * scale) {
                Capsule().fill(tint.opacity(0.55)).frame(width: 34 * scale, height: 3.5 * scale)
                Capsule().fill(Color.primary.opacity(0.10)).frame(height: 3 * scale)
                Capsule().fill(Color.primary.opacity(0.10)).frame(height: 3 * scale).padding(.trailing, 18 * scale)
                Capsule().fill(Color.primary.opacity(0.07)).frame(height: 3 * scale).padding(.trailing, 8 * scale)
            }
            .padding(6 * scale)
            Spacer(minLength: 0)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.black.opacity(0.10), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.18), radius: 4 * scale, y: 1.5 * scale)
    }
}
