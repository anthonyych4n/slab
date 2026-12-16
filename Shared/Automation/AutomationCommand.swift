import Foundation

enum AutomationTool: String, CaseIterable {
    case listWindows = "list_windows"
    case listDisplays = "list_displays"
    case listLayouts = "list_layouts"
    case snapWindow = "snap_window"
    case applyLayout = "apply_layout"
    case focusWindow = "focus_window"
    case openURL = "open_url"
    case openApp = "open_app"
}

enum AutomationPosition: String, CaseIterable {
    case leftHalf = "left_half"
    case rightHalf = "right_half"
    case topHalf = "top_half"
    case bottomHalf = "bottom_half"
    case topLeft = "top_left"
    case topRight = "top_right"
    case bottomLeft = "bottom_left"
    case bottomRight = "bottom_right"
    case maximize
    case firstThird = "first_third"
    case centerThird = "center_third"
    case lastThird = "last_third"
    case firstTwoThirds = "first_two_thirds"
    case lastTwoThirds = "last_two_thirds"
    case center
    case almostMaximize = "almost_maximize"
}

enum AutomationDisplay {
    case id(UInt32), next, previous
}

enum AutomationTarget {
    case id(UInt32)
    case app(String, titleContains: String?)
}

enum AutomationPlacement {
    case position(AutomationPosition)
    case zone(layout: String, zone: String)
}

struct AutomationAssignment {
    let zone: String
    let target: AutomationTarget
}

enum AutomationCommand {
    case listWindows, listDisplays, listLayouts
    case snapWindow(AutomationTarget, AutomationPlacement, AutomationDisplay?)
    case applyLayout(String, [AutomationAssignment], AutomationDisplay?)
    case focusWindow(AutomationTarget)
    case openURL(URL, AutomationPlacement?, AutomationDisplay?)
    case openApp(String, AutomationPlacement?, AutomationDisplay?)

    init(tool: AutomationTool, params: JSONObject) throws {
        let args = try AutomationArguments(params, allowed: tool.parameterNames)
        switch tool {
        case .listWindows: self = .listWindows
        case .listDisplays: self = .listDisplays
        case .listLayouts: self = .listLayouts
        case .snapWindow:
            self = .snapWindow(try args.target(), try args.requiredPlacement(), try args.display())
        case .applyLayout:
            self = .applyLayout(try args.requiredString("layout"), try args.assignments(), try args.display())
        case .focusWindow:
            self = .focusWindow(try args.target())
        case .openURL:
            let placement = try args.openPlacement()
            self = .openURL(try args.webURL(), placement, try args.display())
        case .openApp:
            let placement = try args.openPlacement()
            self = .openApp(try args.requiredString("app"), placement, try args.display())
        }
    }
}

private struct AutomationArguments {
    private let values: JSONObject

    init(_ values: JSONObject, allowed: Set<String>) throws {
        if let unknown = values.keys.sorted().first(where: { !allowed.contains($0) }) {
            throw AutomationError("Unknown argument '\(unknown)'.")
        }
        self.values = values
    }

    func requiredString(_ key: String) throws -> String {
        guard let value = try string(key) else { throw AutomationError("'\(key)' is required.") }
        return value
    }

    private func string(_ key: String) throws -> String? {
        guard let raw = values[key] else { return nil }
        guard let value = raw as? String, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AutomationError("'\(key)' must be a nonempty string.")
        }
        return value
    }

    func target() throws -> AutomationTarget {
        let app = try string("app")
        let title = try string("title_contains")
        if let raw = values["window_id"], app == nil, title == nil {
            guard let id = Self.positiveID(raw) else {
                throw AutomationError("'window_id' must be a positive integer.")
            }
            return .id(id)
        }
        if let app, values["window_id"] == nil { return .app(app, titleContains: title) }
        throw AutomationError("Specify either 'window_id' or 'app'. 'title_contains' requires 'app'.")
    }

    func requiredPlacement() throws -> AutomationPlacement {
        guard let placement = try placement() else {
            throw AutomationError("Specify either 'position' or both 'layout' and 'zone'.")
        }
        return placement
    }

    func openPlacement() throws -> AutomationPlacement? {
        let placement = try placement()
        if placement == nil, values["display"] != nil {
            throw AutomationError("'display' requires a position or layout zone.")
        }
        return placement
    }

    private func placement() throws -> AutomationPlacement? {
        let position = try string("position")
        let layout = try string("layout")
        let zone = try string("zone")
        switch (position, layout, zone) {
        case (nil, nil, nil): return nil
        case (let name?, nil, nil):
            guard let position = AutomationPosition(rawValue: name) else {
                throw AutomationError("Unknown position '\(name)'. See the tool's input schema for supported positions.")
            }
            return .position(position)
        case (nil, let layout?, let zone?): return .zone(layout: layout, zone: zone)
        default: throw AutomationError("Specify either 'position' or both 'layout' and 'zone'.")
        }
    }

    func display() throws -> AutomationDisplay? {
        guard let raw = values["display"] else { return nil }
        if let id = Self.positiveID(raw) { return .id(id) }
        if let string = raw as? String {
            if string == "next" { return .next }
            if string == "previous" { return .previous }
            if string.allSatisfy({ $0.isASCII && $0.isNumber }), let id = UInt32(string), id > 0 { return .id(id) }
        }
        throw AutomationError("'display' must be a positive display ID, 'next', or 'previous'.")
    }

    func assignments() throws -> [AutomationAssignment] {
        guard let items = values["assignments"] as? [JSONObject], !items.isEmpty else {
            throw AutomationError("'assignments' must be a nonempty array of objects.")
        }
        let assignments = try items.map { item in
            let args = try AutomationArguments(item, allowed: ["zone", "window_id", "app"])
            return AutomationAssignment(zone: try args.requiredString("zone"), target: try args.target())
        }
        guard Set(assignments.map(\.zone)).count == assignments.count else {
            throw AutomationError("Assign each zone at most once.")
        }
        return assignments
    }

    func webURL() throws -> URL {
        let text = try requiredString("url")
        guard let components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = components.host, !host.isEmpty, let url = components.url else {
            throw AutomationError("'url' must be an absolute http or https URL with a host.")
        }
        return url
    }

    private static func positiveID(_ value: Any) -> UInt32? {
        guard let value = AutomationJSON.integer(value), value > 0 else { return nil }
        return UInt32(exactly: value)
    }
}
