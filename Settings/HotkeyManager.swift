import AppKit
import KeyboardShortcuts

// MARK: - Shortcut names

// Each `Name` is the persistent identity of a customizable shortcut. The
// `default:` value is what the user gets on first launch and what "Reset to
// Defaults" restores to. Once a user customizes a shortcut, KeyboardShortcuts
// persists their choice to UserDefaults keyed by the Name's raw value.
extension KeyboardShortcuts.Name {
    static let snapLeft     = Self("snapLeft",     default: .init(.leftArrow,  modifiers: [.control, .option]))
    static let snapRight    = Self("snapRight",    default: .init(.rightArrow, modifiers: [.control, .option]))
    static let snapTop      = Self("snapTop",      default: .init(.upArrow,    modifiers: [.control, .option]))
    static let snapBottom   = Self("snapBottom",   default: .init(.downArrow,  modifiers: [.control, .option]))
    static let snapTopLeft  = Self("snapTopLeft",  default: .init(.keypad7,    modifiers: [.control, .option]))
    static let snapTopRight = Self("snapTopRight", default: .init(.keypad9,    modifiers: [.control, .option]))
    static let snapBotLeft  = Self("snapBotLeft",  default: .init(.keypad1,    modifiers: [.control, .option]))
    static let snapBotRight = Self("snapBotRight", default: .init(.keypad3,    modifiers: [.control, .option]))
    static let snapFull     = Self("snapFull",     default: .init(.return,     modifiers: [.control, .option]))
    static let openPicker   = Self("openPicker",   default: .init(.l,          modifiers: [.control, .option]))
    static let unsnap        = Self("unsnap",        default: .init(.z, modifiers: [.control, .option]))
    static let restoreGroup  = Self("restoreGroup",  default: .init(.g, modifiers: [.control, .option]))

    // Thirds are unbound by default: there's no free, memorable ⌃⌥ set that
    // doesn't collide with the defaults above (Rectangle's D/F/G/E/T clashes
    // with ⌃⌥G). Users can bind them in Settings.
    static let firstThird      = Self("firstThird")
    static let centerThird     = Self("centerThird")
    static let lastThird       = Self("lastThird")
    static let firstTwoThirds  = Self("firstTwoThirds")
    static let lastTwoThirds   = Self("lastTwoThirds")
    static let centerWindow    = Self("centerWindow",    default: .init(.c,      modifiers: [.control, .option]))
    static let almostMaximize  = Self("almostMaximize",  default: .init(.return, modifiers: [.control, .option, .shift]))
    static let nextDisplay     = Self("nextDisplay",     default: .init(.rightArrow, modifiers: [.control, .option, .command]))
    static let previousDisplay = Self("previousDisplay", default: .init(.leftArrow,  modifiers: [.control, .option, .command]))
}

// MARK: - Actions

/// User-facing snap actions. `allCases` is the canonical ordering used in the
/// Preferences UI.
enum HotkeyAction: String, CaseIterable, Hashable {
    case snapLeft, snapRight, snapTop, snapBottom
    case snapTopLeft, snapTopRight, snapBotLeft, snapBotRight
    case snapFull
    case firstThird, centerThird, lastThird, firstTwoThirds, lastTwoThirds
    case centerWindow, almostMaximize
    case nextDisplay, previousDisplay
    case openPicker
    case unsnap
    case restoreGroup

    var shortcutName: KeyboardShortcuts.Name {
        switch self {
        case .snapLeft:     return .snapLeft
        case .snapRight:    return .snapRight
        case .snapTop:      return .snapTop
        case .snapBottom:   return .snapBottom
        case .snapTopLeft:  return .snapTopLeft
        case .snapTopRight: return .snapTopRight
        case .snapBotLeft:  return .snapBotLeft
        case .snapBotRight: return .snapBotRight
        case .snapFull:     return .snapFull
        case .firstThird:      return .firstThird
        case .centerThird:     return .centerThird
        case .lastThird:       return .lastThird
        case .firstTwoThirds:  return .firstTwoThirds
        case .lastTwoThirds:   return .lastTwoThirds
        case .centerWindow:    return .centerWindow
        case .almostMaximize:  return .almostMaximize
        case .nextDisplay:     return .nextDisplay
        case .previousDisplay: return .previousDisplay
        case .openPicker:   return .openPicker
        case .unsnap:       return .unsnap
        case .restoreGroup: return .restoreGroup
        }
    }

    /// Section the action is listed under in Settings › Shortcuts. Sections
    /// appear in `HotkeyGroup.allCases` order, actions in `allCases` order.
    var group: HotkeyGroup {
        switch self {
        case .snapLeft, .snapRight, .snapTop, .snapBottom, .snapFull:
            return .halves
        case .snapTopLeft, .snapTopRight, .snapBotLeft, .snapBotRight:
            return .quarters
        case .firstThird, .centerThird, .lastThird, .firstTwoThirds, .lastTwoThirds:
            return .thirds
        case .centerWindow, .almostMaximize:
            return .position
        case .nextDisplay, .previousDisplay:
            return .displays
        case .openPicker, .unsnap, .restoreGroup:
            return .tools
        }
    }

    /// The screen region this action snaps to, as a Y-up unit rect (same
    /// convention as `LayoutZone.unitRect`). Settings draws it as a glyph.
    /// nil for actions that aren't a fixed region; those use `symbolName`.
    /// Thirds are shown for a landscape display (on a portrait display they
    /// become horizontal bands, first = top).
    var regionUnitRect: CGRect? {
        switch self {
        case .snapLeft:     return CGRect(x: 0,   y: 0,   width: 0.5, height: 1)
        case .snapRight:    return CGRect(x: 0.5, y: 0,   width: 0.5, height: 1)
        case .snapTop:      return CGRect(x: 0,   y: 0.5, width: 1,   height: 0.5)
        case .snapBottom:   return CGRect(x: 0,   y: 0,   width: 1,   height: 0.5)
        case .snapTopLeft:  return CGRect(x: 0,   y: 0.5, width: 0.5, height: 0.5)
        case .snapTopRight: return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .snapBotLeft:  return CGRect(x: 0,   y: 0,   width: 0.5, height: 0.5)
        case .snapBotRight: return CGRect(x: 0.5, y: 0,   width: 0.5, height: 0.5)
        case .snapFull:     return CGRect(x: 0,   y: 0,   width: 1,   height: 1)
        case .firstThird, .centerThird, .lastThird, .firstTwoThirds, .lastTwoThirds:
            return thirdsUnitRect(portrait: false)
        case .almostMaximize:
            return Self.almostMaximizeUnitRect
        case .centerWindow, .nextDisplay, .previousDisplay,
             .openPicker, .unsnap, .restoreGroup:
            return nil
        }
    }

    /// SF Symbol for actions without a region.
    var symbolName: String {
        switch self {
        case .openPicker:   return "square.grid.2x2"
        case .unsnap:       return "arrow.uturn.backward"
        case .restoreGroup: return "rectangle.3.group"
        case .centerWindow:    return "rectangle.center.inset.filled"
        case .almostMaximize:  return "arrow.up.left.and.arrow.down.right"
        case .nextDisplay:     return "arrow.right.to.line"
        case .previousDisplay: return "arrow.left.to.line"
        default:            return "macwindow"
        }
    }

    /// The current binding as text ("⌃⌥L"), or nil if unbound.
    @MainActor
    var shortcutDescription: String? {
        KeyboardShortcuts.getShortcut(for: shortcutName)?.description
    }

    /// Label shown in the Preferences UI.
    var displayName: String {
        switch self {
        case .snapLeft:     return "Snap Left"
        case .snapRight:    return "Snap Right"
        case .snapTop:      return "Snap Up"
        case .snapBottom:   return "Snap Down"
        case .snapTopLeft:  return "Top-Left Quarter"
        case .snapTopRight: return "Top-Right Quarter"
        case .snapBotLeft:  return "Bottom-Left Quarter"
        case .snapBotRight: return "Bottom-Right Quarter"
        case .snapFull:     return "Full Screen"
        case .firstThird:      return "First Third"
        case .centerThird:     return "Center Third"
        case .lastThird:       return "Last Third"
        case .firstTwoThirds:  return "First Two Thirds"
        case .lastTwoThirds:   return "Last Two Thirds"
        case .centerWindow:    return "Center Window"
        case .almostMaximize:  return "Almost Maximize"
        case .nextDisplay:     return "Move to Next Display"
        case .previousDisplay: return "Move to Previous Display"
        case .openPicker:   return "Open Layout Picker"
        case .unsnap:       return "Unsnap"
        case .restoreGroup: return "Restore Last Snap Group"
        }
    }

    /// Almost Maximize: 90% of the visible frame, centred.
    static let almostMaximizeUnitRect = CGRect(x: 0.05, y: 0.05, width: 0.9, height: 0.9)

    /// The region a thirds action snaps to, as a Y-up unit rect. On a
    /// landscape display thirds are columns (first = left); on a portrait
    /// display they're rows (first = top). nil for non-thirds actions.
    func thirdsUnitRect(portrait: Bool) -> CGRect? {
        let t: CGFloat = 1.0 / 3
        // (start, length) along the split axis, measured from the "first" end.
        let span: (start: CGFloat, length: CGFloat)
        switch self {
        case .firstThird:     span = (0,     t)
        case .centerThird:    span = (t,     t)
        case .lastThird:      span = (2 * t, t)
        case .firstTwoThirds: span = (0,     2 * t)
        case .lastTwoThirds:  span = (t,     2 * t)
        default:              return nil
        }
        if portrait {
            // Y-up: the "first" (top) end is y = 1.
            return CGRect(x: 0, y: 1 - span.start - span.length, width: 1, height: span.length)
        }
        return CGRect(x: span.start, y: 0, width: span.length, height: 1)
    }
}

/// Sections of Settings › Shortcuts, in display order.
enum HotkeyGroup: String, CaseIterable {
    case halves, quarters, thirds, position, displays, tools

    var title: String {
        switch self {
        case .halves:   return "Halves & Full Screen"
        case .quarters: return "Quarters"
        case .thirds:   return "Thirds"
        case .position: return "Size & Position"
        case .displays: return "Displays"
        case .tools:    return "Tools"
        }
    }
}

// MARK: - Manager

/// Wires each `HotkeyAction` to a `KeyboardShortcuts.onKeyDown` handler.
/// Handlers persist for the app's lifetime; teardown clears them on quit.
final class HotkeyManager {

    func setup(handler: @escaping (HotkeyAction) -> Void) {
        for action in HotkeyAction.allCases {
            KeyboardShortcuts.onKeyDown(for: action.shortcutName) {
                handler(action)
            }
        }
    }

    func teardown() {
        KeyboardShortcuts.removeAllHandlers()
    }

    /// Wipe any user customizations and restore the built-in defaults for
    /// every action. Used by the "Reset to Defaults" button.
    static func resetAllToDefaults() {
        for action in HotkeyAction.allCases {
            KeyboardShortcuts.reset(action.shortcutName)
        }
    }
}
