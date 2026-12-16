#if !APP_STORE
import Cocoa

@MainActor
final class WindowAutomation {
    private let windows: WindowManager
    private let workspace = NSWorkspace.shared

    init(windows: WindowManager) {
        self.windows = windows
    }

    func handle(_ request: AutomationRequest, isActive: @escaping () -> Bool) async throws -> Any {
        try checkAccess(isActive)
        guard let tool = AutomationTool(rawValue: request.method) else {
            throw AutomationError("Unknown automation method.")
        }
        switch try AutomationCommand(tool: tool, params: request.params) {
        case .listWindows:
            return windowList()
        case .listDisplays:
            return displayList()
        case .listLayouts:
            return layoutList()
        case .snapWindow(let target, let placement, let display):
            return try snap(resolve(target, in: windows.enumerateWindows()), frame: frameResolver(placement), display: display)
        case .applyLayout(let layout, let assignments, let display):
            return try applyLayout(layout, assignments: assignments, display: display)
        case .focusWindow(let target):
            let window = try resolve(target, in: windows.enumerateWindows())
            guard windows.focus(window) else { throw AutomationError("Slab could not focus that window.") }
            return ["window_id": window.id, "focused": true] as JSONObject
        case .openURL(let url, let placement, let display):
            return try await openURL(url, placement: placement, display: display, isActive: isActive)
        case .openApp(let name, let placement, let display):
            return try await openApp(name, placement: placement, display: display, isActive: isActive)
        }
    }

    private func checkAccess(_ isActive: () -> Bool) throws {
        guard isActive(), Defaults.automationEnabled else { throw AutomationError.unavailable }
        guard PermissionsChecker.isGranted() else {
            throw AutomationError("Give Slab Accessibility access in System Settings → Privacy & Security → Accessibility.")
        }
    }

    private var layouts: [AnyLayoutTemplate] { builtInLayouts + Defaults.customLayouts.map(AnyLayoutTemplate.init) }

    private func windowList() -> [JSONObject] {
        var titleCache: [pid_t: [CGWindowID: String]] = [:]
        return windows.enumerateWindows().map { window in
            let title = windowTitle(of: window, cache: &titleCache)
            let display = NSScreen.screens.isEmpty ? nil : displayID(ScreenManager.bestScreen(for: window.frame))
            return [
                "window_id": window.id, "app": window.appName, "bundle_id": window.appBundleID as Any? ?? NSNull(),
                "title": title, "frame": Self.jsonFrame(window.frame), "display_id": display as Any? ?? NSNull()
            ]
        }
    }

    private func displayList() -> [JSONObject] {
        let primary = NSScreen.screens.first
        return ScreenManager.orderedScreens().compactMap { screen in
            guard let id = displayID(screen) else { return nil }
            return [
                "id": id, "name": screen.localizedName, "is_main": screen == primary,
                "frame": Self.jsonFrame(ScreenManager.toQuartz(screen.frame)),
                "visible_frame": Self.jsonFrame(ScreenManager.toQuartz(screen.visibleFrame))
            ]
        }
    }

    private func layoutList() -> [JSONObject] {
        layouts.map { layout in
            ["id": layout.id, "name": layout.name, "zones": layout.zones.map { ["id": $0.id, "label": $0.label] }]
        }
    }

    private func resolve(_ target: AutomationTarget, in available: [WindowInfo]) throws -> WindowInfo {
        switch target {
        case .id(let id):
            guard let match = available.first(where: { $0.id == id }) else {
                throw AutomationError("Window \(id) is no longer visible. Call list_windows to refresh its ID.")
            }
            return match
        case .app(let name, let title):
            let candidates = available.filter { matches(name, name: $0.appName, bundleID: $0.appBundleID) }
            if let title {
                var titleCache: [pid_t: [CGWindowID: String]] = [:]
                if let match = candidates.first(where: { window in
                    windowTitle(of: window, cache: &titleCache).localizedCaseInsensitiveContains(title)
                }) { return match }
            } else if let match = candidates.first {
                return match
            }
            throw AutomationError("No visible window matches that app and title. Call list_windows to find a window.")
        }
    }

    private func windowTitle(of window: WindowInfo, cache: inout [pid_t: [CGWindowID: String]]) -> String {
        if !window.windowTitle.isEmpty { return window.windowTitle }
        if cache[window.pid] == nil { cache[window.pid] = windows.accessibilityTitles(for: window.pid) }
        return cache[window.pid]?[window.id] ?? ""
    }

    private func matches(_ query: String, name: String?, bundleID: String?) -> Bool {
        name?.caseInsensitiveCompare(query) == .orderedSame || bundleID?.caseInsensitiveCompare(query) == .orderedSame
    }

    private func displayID(_ screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    private func screen(for display: AutomationDisplay?, window: WindowInfo) throws -> NSScreen {
        let screens = ScreenManager.orderedScreens()
        guard !screens.isEmpty else { throw AutomationError("No display is available.") }
        let current = ScreenManager.bestScreen(for: window.frame)
        switch display {
        case nil: return current
        case .id(let id):
            guard let screen = screens.first(where: { displayID($0) == id }) else {
                throw AutomationError("Display \(id) is no longer available. Call list_displays to refresh its ID.")
            }
            return screen
        case .next, .previous:
            let index = screens.firstIndex(of: current) ?? 0
            let offset = if case .next = display { 1 } else { -1 }
            let target = WindowGeometry.display(after: index, offset: offset, in: Array(screens.indices))
            return screens[target ?? index]
        }
    }

    private func layout(named name: String) throws -> AnyLayoutTemplate {
        let available = layouts
        if let exact = available.first(where: { $0.id == name }) { return exact }
        let matches = available.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        guard matches.count == 1, let found = matches.first else {
            throw AutomationError("Layout '\(name)' is missing or ambiguous. Use an ID from list_layouts.")
        }
        return found
    }

    private func zone(named name: String, in layout: AnyLayoutTemplate) throws -> LayoutZone {
        if let exact = layout.zones.first(where: { $0.id == name }) { return exact }
        let matches = layout.zones.filter { $0.label.caseInsensitiveCompare(name) == .orderedSame }
        guard matches.count == 1, let found = matches.first else {
            throw AutomationError("Zone '\(name)' is missing or ambiguous in this layout. Use a zone ID from list_layouts.")
        }
        return found
    }

    private typealias FrameResolver = (WindowInfo, NSScreen) -> CGRect

    private func frameResolver(_ placement: AutomationPlacement) throws -> FrameResolver {
        switch placement {
        case .position(let position):
            return { position.quartzFrame(for: $0, on: $1) }
        case .zone(let layoutName, let zoneName):
            let layout = try layout(named: layoutName)
            let zone = try zone(named: zoneName, in: layout)
            return { _, screen in layout.quartzFrame(for: zone, on: screen) }
        }
    }

    private func snap(_ window: WindowInfo, frame: FrameResolver, display: AutomationDisplay?) throws -> JSONObject {
        let target = try screen(for: display, window: window)
        return try snap(window, to: frame(window, target))
    }

    private func snap(_ window: WindowInfo, to frame: CGRect) throws -> JSONObject {
        windows.cycleTracker.reset()
        guard let landed = windows.snap(window, to: frame) else { throw AutomationError("Slab could not move that window.") }
        return ["window_id": window.id, "frame": Self.jsonFrame(landed)]
    }

    private func applyLayout(
        _ name: String, assignments: [AutomationAssignment], display: AutomationDisplay?
    ) throws -> JSONObject {
        let layout = try layout(named: name)
        let available = windows.enumerateWindows()
        let resolved = try assignments.map { assignment in
            (window: try resolve(assignment.target, in: available), zone: try zone(named: assignment.zone, in: layout))
        }
        guard let first = resolved.first,
              Set(resolved.map(\.window.id)).count == resolved.count,
              Set(resolved.map(\.zone.id)).count == resolved.count else {
            throw AutomationError("Each window and zone must appear at most once in the layout assignments.")
        }
        let target = try screen(for: display, window: first.window)
        let results = resolved.map { entry -> JSONObject in
            do {
                var result = try snap(entry.window, to: layout.quartzFrame(for: entry.zone, on: target))
                result["zone"] = entry.zone.id
                return result
            } catch {
                return ["zone": entry.zone.id, "window_id": entry.window.id, "error": error.localizedDescription]
            }
        }
        var result: JSONObject = ["layout": layout.id, "display_id": displayID(target) as Any? ?? NSNull(), "assignments": results]
        if results.contains(where: { $0["error"] != nil }) {
            result["message"] = "Slab could not move every assigned window."
            throw AutomationError(try AutomationJSON.text(result))
        }
        return result
    }

    private func openURL(
        _ url: URL, placement: AutomationPlacement?, display: AutomationDisplay?, isActive: () -> Bool
    ) async throws -> JSONObject {
        let frame = try placement.map(frameResolver)
        try validateDisplay(display)
        guard let browser = workspace.urlForApplication(toOpen: url) else {
            throw AutomationError("Could not find the default browser for that URL.")
        }
        let running = workspace.runningApplications.first { $0.bundleURL == browser }
        let previous = frame == nil ? nil : windows.focusedWindow(of: running)
        let application = try await launch { complete in
            workspace.open([url], withApplicationAt: browser, configuration: NSWorkspace.OpenConfiguration(), completionHandler: complete)
        }
        return try await opened(application, frame: frame, display: display, previous: previous, isActive: isActive)
    }

    private func openApp(
        _ name: String, placement: AutomationPlacement?, display: AutomationDisplay?, isActive: () -> Bool
    ) async throws -> JSONObject {
        let frame = try placement.map(frameResolver)
        try validateDisplay(display)
        let running = workspace.runningApplications.first { matches(name, name: $0.localizedName, bundleID: $0.bundleIdentifier) }
        let location = running?.bundleURL ?? workspace.urlForApplication(withBundleIdentifier: name) ?? applicationURL(named: name)
        guard let location else { throw AutomationError("Could not find that app. Try its bundle ID.") }
        let application = try await launch { complete in
            workspace.openApplication(at: location, configuration: NSWorkspace.OpenConfiguration(), completionHandler: complete)
        }
        return try await opened(application, frame: frame, display: display, previous: nil, isActive: isActive)
    }

    private func launch(
        _ open: (@escaping (NSRunningApplication?, Error?) -> Void) -> Void
    ) async throws -> NSRunningApplication {
        let pid: pid_t = try await withCheckedThrowingContinuation { continuation in
            open { app, error in
                if let app {
                    continuation.resume(returning: app.processIdentifier)
                } else {
                    continuation.resume(throwing: error ?? AutomationError("macOS could not open the app."))
                }
            }
        }
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            throw AutomationError("The app closed before Slab could arrange its window.")
        }
        return app
    }

    private func applicationURL(named name: String) -> URL? {
        // The Launch Services lookup by name also finds apps installed outside /Applications.
        guard !name.contains("/"), let path = workspace.fullPath(forApplication: name) else { return nil }
        let url = URL(fileURLWithPath: path)
        return url.pathExtension.caseInsensitiveCompare("app") == .orderedSame ? url : nil
    }

    private func validateDisplay(_ display: AutomationDisplay?) throws {
        if case .id(let id) = display, !NSScreen.screens.contains(where: { displayID($0) == id }) {
            throw AutomationError("Display \(id) is no longer available. Call list_displays to refresh its ID.")
        }
    }

    private func opened(
        _ app: NSRunningApplication, frame: FrameResolver?, display: AutomationDisplay?,
        previous: WindowInfo?, isActive: () -> Bool
    ) async throws -> JSONObject {
        var result: JSONObject = [
            "app": app.localizedName ?? "", "bundle_id": app.bundleIdentifier as Any? ?? NSNull(), "opened": true
        ]
        guard let frame else { return result }
        // Reuse the app's existing window for a new browser tab, after giving
        // the browser a moment to create or focus a different window.
        let start = ProcessInfo.processInfo.systemUptime
        repeat {
            try checkAccess(isActive)
            let elapsed = ProcessInfo.processInfo.systemUptime - start
            if let window = windows.focusedWindow(of: app),
               previous == nil || previous?.id != window.id || elapsed >= 0.7 {
                result.merge(try snap(window, frame: frame, display: display)) { _, value in value }
                return result
            }
            try await Task.sleep(nanoseconds: 100_000_000)
        } while ProcessInfo.processInfo.systemUptime - start < 2
        throw AutomationError("The app opened, but Slab didn't find a window to snap. Try list_windows when its window appears.")
    }

    private static func jsonFrame(_ frame: CGRect) -> JSONObject {
        ["x": frame.minX, "y": frame.minY, "width": frame.width, "height": frame.height]
    }
}
#endif
