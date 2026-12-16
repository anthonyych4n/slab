import Foundation
import ServiceManagement

enum Defaults {

    // MARK: - General

    static var isFirstLaunch: Bool {
        get { UserDefaults.standard.object(forKey: "isFirstLaunch") == nil
              || UserDefaults.standard.bool(forKey: "isFirstLaunch") }
        set { UserDefaults.standard.set(newValue, forKey: "isFirstLaunch") }
    }

    static var snapOnDragEnabled: Bool {
        get { bool("snapOnDragEnabled", default: true) }
        set { UserDefaults.standard.set(newValue, forKey: "snapOnDragEnabled") }
    }

    /// Allowed range for the edge hot zone, in points. Below 20 pt the edge
    /// is too hard to hit; Settings' slider uses this range.
    static let hotZoneRange: ClosedRange<CGFloat> = 20...48

    /// Width/height of hot zone area at screen edges, in points. Always
    /// within `hotZoneRange` (default 20), whatever is stored.
    static var hotZoneThreshold: CGFloat {
        get {
            let v = UserDefaults.standard.double(forKey: "hotZoneThreshold")
            return v > 0 ? clamp(CGFloat(v), to: hotZoneRange) : 20.0
        }
        set { UserDefaults.standard.set(Double(clamp(newValue, to: hotZoneRange)), forKey: "hotZoneThreshold") }
    }

    static let automationEnabledKey = "automationEnabled"

    static var automationEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: automationEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: automationEnabledKey) }
    }

    // MARK: - Window management

    /// Pressing the same half-snap shortcut again on the same window cycles
    /// its width (left/right) or height (top/bottom) through 1/2, 1/3, 2/3.
    static var cycleSizesOnRepeat: Bool {
        get { bool("cycleSizesOnRepeat", default: true) }
        set { UserDefaults.standard.set(newValue, forKey: "cycleSizesOnRepeat") }
    }

    /// Dragging a window Slab snapped restores the size it had before the
    /// snap, keeping the title bar under the cursor.
    static var restoreSizeOnDragOut: Bool {
        get { bool("restoreSizeOnDragOut", default: true) }
        set { UserDefaults.standard.set(newValue, forKey: "restoreSizeOnDragOut") }
    }

    /// Allowed range for `windowGap`, in points.
    static let windowGapRange: ClosedRange<CGFloat> = 0...40

    /// Space between snapped windows, and between windows and the screen
    /// edges, in points. 0 (default) tiles edge to edge.
    static var windowGap: CGFloat {
        get { clamp(CGFloat(UserDefaults.standard.double(forKey: "windowGap")), to: windowGapRange) }
        set { UserDefaults.standard.set(Double(clamp(newValue, to: windowGapRange)), forKey: "windowGap") }
    }

    private static func bool(_ key: String, default value: Bool) -> Bool {
        UserDefaults.standard.object(forKey: key) == nil ? value : UserDefaults.standard.bool(forKey: key)
    }

    private static func clamp(_ v: CGFloat, to range: ClosedRange<CGFloat>) -> CGFloat {
        guard v.isFinite else { return range.lowerBound }
        return min(max(v, range.lowerBound), range.upperBound)
    }

    // MARK: - Custom Layouts

    static var customLayouts: [CustomLayout] {
        get {
            guard let data = UserDefaults.standard.data(forKey: "customLayouts"),
                  let layouts = try? JSONDecoder().decode([CustomLayout].self, from: data)
            else { return [] }
            return layouts
        }
        set {
            let data = try? JSONEncoder().encode(newValue)
            UserDefaults.standard.set(data, forKey: "customLayouts")
        }
    }

    // MARK: - Config Import / Export

    private struct Config: Codable {
        var hotZoneThreshold: Double
        var snapOnDragEnabled: Bool
        var customLayouts: [CustomLayout]
        // Optional so configs exported before these settings existed still import.
        var windowGap: Double?
        var cycleSizesOnRepeat: Bool?
        var restoreSizeOnDragOut: Bool?
    }

    static func exportConfig(to url: URL) throws {
        let config = Config(
            hotZoneThreshold: Double(hotZoneThreshold),
            snapOnDragEnabled: snapOnDragEnabled,
            customLayouts: customLayouts,
            windowGap: Double(windowGap),
            cycleSizesOnRepeat: cycleSizesOnRepeat,
            restoreSizeOnDragOut: restoreSizeOnDragOut
        )
        let data = try JSONEncoder().encode(config)
        try data.write(to: url)
    }

    static func importConfig(from url: URL) throws {
        let data = try Data(contentsOf: url)
        let config = try JSONDecoder().decode(Config.self, from: data)
        hotZoneThreshold   = CGFloat(config.hotZoneThreshold)
        snapOnDragEnabled  = config.snapOnDragEnabled
        customLayouts      = config.customLayouts
        if let gap = config.windowGap { windowGap = CGFloat(gap) }
        if let cycle = config.cycleSizesOnRepeat { cycleSizesOnRepeat = cycle }
        if let restore = config.restoreSizeOnDragOut { restoreSizeOnDragOut = restore }
    }

    // MARK: - Launch at Login

    static var launchAtLogin: Bool {
        get {
            if #available(macOS 13, *) {
                return SMAppService.mainApp.status == .enabled
            }
            return false
        }
        set {
            if #available(macOS 13, *) {
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    print("[Slab] Launch-at-login error: \(error)")
                }
            }
        }
    }
}
