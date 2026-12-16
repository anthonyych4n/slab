import Cocoa
import ApplicationServices

final class PermissionsChecker {

    private static var pollTimer: Timer?
    private static var onGranted: (@MainActor () -> Void)?

    /// Call once at launch. If access is already granted, `onGranted` fires
    /// immediately. Otherwise it polls until access is granted, first showing
    /// the system prompt when `prompt` is true. On first launch the welcome
    /// window asks instead, so the two don't appear on top of each other.
    @MainActor static func requestIfNeeded(prompt: Bool = true, onGranted: @escaping @MainActor () -> Void) {
        self.onGranted = onGranted

        if AXIsProcessTrusted() {
            onGranted()
            return
        }

        if prompt { promptForAccess() }

        // Poll until the user grants access
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if AXIsProcessTrusted() {
                pollTimer?.invalidate()
                pollTimer = nil
                DispatchQueue.main.async { self.onGranted?() }
            }
        }
    }

    /// Shows the system "would like to control this computer" prompt, which
    /// also adds Slab to the Accessibility list in System Settings.
    static func promptForAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    static func isGranted() -> Bool {
        return AXIsProcessTrusted()
    }

    /// Opens System Settings › Privacy & Security › Accessibility, where the
    /// user flips Slab's switch.
    static func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}
