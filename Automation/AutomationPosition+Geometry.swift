import Cocoa

extension AutomationPosition {
    private var action: HotkeyAction {
        switch self {
        case .leftHalf: return .snapLeft
        case .rightHalf: return .snapRight
        case .topHalf: return .snapTop
        case .bottomHalf: return .snapBottom
        case .topLeft: return .snapTopLeft
        case .topRight: return .snapTopRight
        case .bottomLeft: return .snapBotLeft
        case .bottomRight: return .snapBotRight
        case .maximize: return .snapFull
        case .firstThird: return .firstThird
        case .centerThird: return .centerThird
        case .lastThird: return .lastThird
        case .firstTwoThirds: return .firstTwoThirds
        case .lastTwoThirds: return .lastTwoThirds
        case .center: return .centerWindow
        case .almostMaximize: return .almostMaximize
        }
    }

    func unitRect(portrait: Bool) -> CGRect? {
        action.thirdsUnitRect(portrait: portrait) ?? action.regionUnitRect
    }

    func quartzFrame(for window: WindowInfo, on screen: NSScreen) -> CGRect {
        guard let unit = unitRect(portrait: ScreenManager.isPortrait(screen)) else {
            return WindowManager.centeredSnapFrame(size: window.frame.size, on: screen)
        }
        let gap = self == .almostMaximize ? 0 : Defaults.windowGap
        return ScreenManager.frame(forUnitRect: unit, on: screen, gap: gap)
    }
}
