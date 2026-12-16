import Foundation

extension AutomationTool {
    var definition: JSONObject {
        var definition: JSONObject = [
            "name": rawValue, "description": description, "inputSchema": inputSchema
        ]
        if self == .listWindows || self == .listDisplays || self == .listLayouts {
            definition["annotations"] = ["readOnlyHint": true]
        }
        return definition
    }

    var parameterNames: Set<String> { Set(properties.keys) }

    private var description: String {
        switch self {
        case .listWindows: return "List visible windows in front-to-back order with app names, bundle IDs, titles, frames and display IDs."
        case .listDisplays: return "List displays with IDs, names, full and usable frames, and which is the main display."
        case .listLayouts: return "List built-in and custom layouts with their IDs, names and the IDs and labels of their zones."
        case .snapWindow: return "Move and resize a window to a position or layout zone. Returns its final frame."
        case .applyLayout: return "Place multiple windows in distinct zones of one layout on a single display. Returns per-window results."
        case .focusWindow: return "Bring a window to the front and focus it. Use list_windows to choose an exact window."
        case .openURL: return "Open an HTTP(S) URL in the default browser. Optionally wait briefly and snap the browser window."
        case .openApp: return "Launch or activate a Mac app by bundle ID or name. Optionally wait briefly and snap its window."
        }
    }

    private var properties: JSONObject {
        switch self {
        case .listWindows, .listDisplays, .listLayouts: return [:]
        case .snapWindow: return Self.target.merging(Self.placement) { _, placement in placement }
        case .focusWindow: return Self.target
        case .applyLayout:
            let item = Self.object(
                ["zone": Self.zone, "window_id": Self.windowID, "app": Self.app],
                required: ["zone"], constraints: [Self.targetChoice(includeTitle: false)]
            )
            return [
                "layout": Self.layout, "display": Self.display,
                "assignments": ["type": "array", "minItems": 1, "items": item,
                                "description": "One existing window per zone. Use distinct zones and windows."]
            ]
        case .openURL:
            var properties = Self.placement
            properties["url"] = Self.string("Absolute HTTP or HTTPS URL, such as http://localhost:3000.")
            return properties
        case .openApp:
            var properties = Self.placement
            properties["app"] = Self.string("Installed application bundle ID (preferred) or name, such as com.apple.Terminal.")
            return properties
        }
    }

    private var inputSchema: JSONObject {
        switch self {
        case .snapWindow:
            return Self.object(properties, constraints: [Self.targetChoice(), Self.placementChoice(optional: false)])
        case .focusWindow:
            return Self.object(properties, constraints: [Self.targetChoice()])
        case .applyLayout:
            return Self.object(properties, required: ["layout", "assignments"])
        case .openURL, .openApp:
            return Self.object(
                properties, required: [self == .openURL ? "url" : "app"],
                constraints: [Self.placementChoice(optional: true)]
            )
        case .listWindows, .listDisplays, .listLayouts: return Self.object(properties)
        }
    }

    private static let windowID: JSONObject = [
        "type": "integer", "minimum": 1, "maximum": UInt32.max, "description": "Exact window ID from list_windows."
    ]
    private static let app = string("Application name or bundle ID. If several visible windows match, use the frontmost one.")
    private static let target: JSONObject = [
        "window_id": windowID, "app": app,
        "title_contains": string("Case-insensitive window title substring for use with app."),
    ]
    private static let layout = string("Layout ID from list_layouts, or its unique name.")
    private static let zone = string("Zone ID from list_layouts, or its unique label within this layout.")
    private static let display: JSONObject = [
        "description": "Display ID from list_displays, or next/previous relative to the window. Defaults to the window's display.",
        "anyOf": [
            ["type": "integer", "minimum": 1, "maximum": UInt32.max] as JSONObject,
            ["type": "string", "pattern": "^([0-9]+|next|previous)$"]
        ]
    ]
    private static let placement: JSONObject = [
        "position": [
            "type": "string", "enum": AutomationPosition.allCases.map(\.rawValue),
            "description": "Fixed snap position. Thirds follow display orientation. Center keeps the current size where possible."
        ],
        "layout": layout, "zone": zone, "display": display
    ]

    private static func string(_ description: String) -> JSONObject {
        ["type": "string", "minLength": 1, "description": description]
    }

    private static func object(
        _ properties: JSONObject, required: [String] = [], constraints: [JSONObject] = []
    ) -> JSONObject {
        var schema: JSONObject = ["type": "object", "properties": properties, "additionalProperties": false]
        if !required.isEmpty { schema["required"] = required }
        if !constraints.isEmpty { schema["allOf"] = constraints }
        return schema
    }

    private static func targetChoice(includeTitle: Bool = true) -> JSONObject {
        let excluded = includeTitle ? ["app", "title_contains"] : ["app"]
        return ["oneOf": [choice(requiring: ["window_id"], excluding: excluded),
                          choice(requiring: ["app"], excluding: ["window_id"])]]
    }

    private static func placementChoice(optional: Bool) -> JSONObject {
        var choices = [choice(requiring: ["position"], excluding: ["layout", "zone"]),
                       choice(requiring: ["layout", "zone"], excluding: ["position"])]
        if optional { choices.append(choice(requiring: [], excluding: ["position", "layout", "zone", "display"])) }
        return ["oneOf": choices]
    }

    private static func choice(requiring keys: [String], excluding excluded: [String]) -> JSONObject {
        ["required": keys, "not": ["anyOf": excluded.map { ["required": [$0]] }]]
    }
}
