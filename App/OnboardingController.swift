import Cocoa
import SwiftUI
import ApplicationServices

final class OnboardingController {

    private static var window: NSWindow?

    static func show() {
        // Always a fresh window, so the hero animation and entrance replay.
        window?.close()

        let size = NSSize(width: 560, height: 650)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Welcome to Slab"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false

        let hosting = NSHostingView(rootView: OnboardingView(onFinish: { [weak window] in window?.close() }))
        hosting.sizingOptions = []
        window.contentView = hosting
        window.setContentSize(size)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }
}

private struct OnboardingView: View {
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var trusted = AXIsProcessTrusted()
    private let poll = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            hero
                .modifier(Entrance(index: 0, appeared: appeared, reduceMotion: reduceMotion))

            VStack(spacing: 6) {
                Text("Welcome to Slab")
                    .font(Theme.Typeface.display)
                Text("Snap windows into tidy layouts by dragging them to an edge of the screen, or with a keystroke.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 48)
            .padding(.top, 22)
            .modifier(Entrance(index: 1, appeared: appeared, reduceMotion: reduceMotion))

            HStack(alignment: .top, spacing: 10) {
                FeatureTile(symbol: "cursorarrow.motionlines",
                            title: "Drag to an edge",
                            detail: "Halves, quarters, full screen, and a flyout of layouts.")
                FeatureTile(symbol: "square.grid.2x2",
                            title: "Pick a layout",
                            detail: "\(HotkeyAction.openPicker.shortcutDescription ?? "⌃⌥L") places several windows at once.")
                FeatureTile(symbol: "keyboard",
                            title: "Use the keyboard",
                            detail: "⌃⌥ and an arrow key. Rebind anything in Settings.")
            }
            .padding(.horizontal, 28)
            .padding(.top, 22)
            .modifier(Entrance(index: 2, appeared: appeared, reduceMotion: reduceMotion))

            PermissionCard(trusted: trusted)
                .padding(.horizontal, 28)
                .padding(.top, 14)
                .modifier(Entrance(index: 3, appeared: appeared, reduceMotion: reduceMotion))

            Spacer(minLength: 0)

            HStack {
                Text("Slab lives in your menu bar.")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(trusted ? "Start Snapping" : "Continue", action: onFinish)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        .frame(width: 560, height: 650)
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea()
        .onAppear { appeared = true }
        .onReceive(poll) { _ in
            let now = AXIsProcessTrusted()
            if now != trusted { withAnimation(Theme.Motion.snappy) { trusted = now } }
        }
    }

    private var hero: some View {
        ZStack {
            RadialGradient(colors: [Color.accentColor.opacity(0.28), Color.accentColor.opacity(0)],
                           center: .top, startRadius: 0, endRadius: 340)
            LayoutDemoView()
                .frame(width: 400)
                .shadow(color: .black.opacity(0.22), radius: 22, y: 10)
                .padding(.top, 34)
        }
        .frame(height: 300)
    }
}

/// One-time staggered entrance: each block fades up and un-blurs ~80 ms after
/// the one before it. Only used here, where the sequence helps you read the
/// window top to bottom; never on frequent interactions.
private struct Entrance: ViewModifier {
    let index: Int
    let appeared: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 12)
            .blur(radius: appeared || reduceMotion ? 0 : 4)
            .animation(.spring(response: 0.55, dampingFraction: 0.86).delay(Double(index) * 0.08),
                       value: appeared)
    }
}

private struct FeatureTile: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.accentColor.opacity(0.12))
                )
            Text(title)
                .font(Theme.Typeface.title)
            Text(detail)
                .font(Theme.Typeface.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(highlighted: false, radius: 14)
    }
}

private struct PermissionCard: View {
    let trusted: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: trusted ? "checkmark.shield.fill" : "lock.shield.fill")
                .font(.system(size: 18))
                .foregroundStyle(trusted ? Color.green : Color.accentColor)
                .frame(width: 36, height: 36)
                .background(Circle().fill((trusted ? Color.green : Color.accentColor).opacity(0.14)))
            VStack(alignment: .leading, spacing: 2) {
                Text(trusted ? "You're all set" : "One permission to go")
                    .font(Theme.Typeface.title)
                Text(trusted
                     ? "Accessibility access is on. Try dragging a window to the left edge."
                     : "Slab moves and resizes windows through macOS Accessibility. Turn it on for Slab in System Settings.")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if trusted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.green)
                    .transition(.scale.combined(with: .opacity))
            } else {
                VStack(alignment: .trailing, spacing: 4) {
                    Button("Grant Access") { PermissionsChecker.promptForAccess() }
                        .buttonStyle(.borderedProminent)
                    Button("Open Settings") { PermissionsChecker.openAccessibilitySettings() }
                        .buttonStyle(.plain)
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(Color.accentColor)
                }
                .transition(.opacity)
            }
        }
        .padding(14)
        .cardSurface(highlighted: !trusted, radius: 14)
    }
}
