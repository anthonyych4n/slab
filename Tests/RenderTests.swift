import AppKit
import SwiftUI
import XCTest
@testable import Slab

@MainActor
final class RenderTests: XCTestCase {
    private let suite = "SlabRenderTests.\(UUID().uuidString)"

    override func setUp() {
        super.setUp()
        // KeyboardShortcuts.Name may install missing defaults on first use,
        // independently of SwiftUI's defaultAppStorage.
        let defaults = UserDefaults.standard
        let keys = HotkeyAction.allCases.map { "KeyboardShortcuts_\($0.rawValue)" }
        let absent = keys.filter { defaults.object(forKey: $0) == nil }
        addTeardownBlock {
            for key in absent where defaults.object(forKey: key) != nil {
                defaults.removeObject(forKey: key)
            }
        }
    }

    private func render<Content: View>(
        _ content: Content, _ width: CGFloat, _ height: CGFloat, bitmap: Bool = false,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let storage = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { storage.removePersistentDomain(forName: suite) }
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            try autoreleasepool {
                let label = "\(Content.self) \(appearance.rawValue)"
                let host = NSHostingView(rootView: content.defaultAppStorage(storage))
                host.appearance = try XCTUnwrap(NSAppearance(named: appearance))
                host.frame = NSRect(x: 0, y: 0, width: width, height: height)
                host.layoutSubtreeIfNeeded()
                XCTAssertNil(host.window, label, file: file, line: line)
                let size = host.fittingSize
                for dimension in [size.width, size.height] {
                    XCTAssertTrue(dimension.isFinite && dimension > 0 && dimension < 10_000, "\(label) \(size)", file: file, line: line)
                }
                if bitmap {
                    let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                    let bytes = try XCTUnwrap(rep.bitmapData)
                    let pixels = UnsafeMutableBufferPointer(start: bytes, count: rep.bytesPerRow * rep.pixelsHigh)
                    pixels.update(repeating: 0)
                    host.cacheDisplay(in: host.bounds, to: rep)
                    XCTAssertTrue(pixels.contains { $0 != 0 }, label, file: file, line: line)
                }
            }
        }
    }

    private var windows: [WindowInfo] {
        let frame = CGRect(x: 20, y: 40, width: 640, height: 480)
        return [
            WindowInfo(id: 1, pid: 101, appName: "Editor", windowTitle: "Notes", appBundleID: "test.editor", appIcon: SlabMark.menuBarImage(), frame: frame),
            WindowInfo(id: 2, pid: 102, appName: "Browser", windowTitle: "", appBundleID: nil, appIcon: nil, frame: frame)
        ]
    }

    func testSettingsNavigation() throws {
        for pane in SettingsPane.allCases {
            try render(PreferencesView(initialPane: pane), 780, 560)
        }
    }

    func testStandaloneSettingsPanes() throws {
        try render(GeneralPane(), 565, 560)
        try render(ShortcutsPane(), 565, 560)
        try render(LayoutsPane(), 565, 560)
        try render(AssistantsPane(), 565, 560)
        try render(AboutPane(), 565, 560)
    }

    func testLayoutEditorRequests() throws {
        let template = try XCTUnwrap(builtInLayouts.first)
        let custom = CustomLayout(id: "fixture", name: "Fixture", zones: template.zones)
        for request in [LayoutEditorRequest.new, .edit(custom), .duplicate(template)] {
            try render(CustomLayoutEditor(request: request) { _ in XCTFail("Unexpected save") }, 840, 570)
        }
    }

    func testOnboarding() throws {
        try render(OnboardingView { XCTFail("Unexpected completion") }, 560, 650)
    }

    func testMenuPopoverWithAndWithoutTarget() throws {
        let unexpected = { XCTFail("Unexpected menu action") }
        let actions = MenuPopoverActions(snap: { _, _ in unexpected() }, openPicker: unexpected, restoreGroup: unexpected,
                                         openSettings: unexpected, grantAccess: unexpected, quit: unexpected)
        for enabled in [false, true] {
            let target = enabled ? windows.first : nil
            try render(MenuPopoverView(targetAppName: target?.appName, targetAppIcon: target?.appIcon,
                                       hasRestorableGroup: enabled, isTrusted: enabled, actions: actions), 304, 500)
        }
    }

    func testLayoutPickerSteps() throws {
        let layout = try XCTUnwrap(builtInLayouts.first { $0.zones.count > 1 })
        let custom = CustomLayout(id: "fixture", name: "Fixture", zones: layout.zones)
        let model = LayoutPickerModel(builtIn: [layout], custom: [AnyLayoutTemplate(custom)], windows: windows)
        try render(LayoutPickerRootView(model: model), 700, 480)
        model.choose(0)
        XCTAssertEqual(model.step, .arrange)
        XCTAssertEqual(model.layout?.id, layout.id)
        try render(LayoutPickerRootView(model: model), 700, 480)
    }

    func testSnapAssistPicker() throws {
        let layout = try XCTUnwrap(builtInLayouts.first { $0.zones.count > 1 })
        let zone = try XCTUnwrap(layout.zones.last)
        try render(SnapAssistPickerView(layout: layout, zone: zone, candidates: windows,
                                        onPick: { _ in XCTFail("Unexpected pick") }, onSkip: { XCTFail("Unexpected skip") }), 500, 360)
    }

    func testFlyoutWithAndWithoutHover() throws {
        let geometry = FlyoutGeometry(layouts: flyoutLayouts)
        let layout = try XCTUnwrap(geometry.layouts.first)
        let zone = try XCTUnwrap(layout.zones.first)
        let model = FlyoutModel()
        model.appName = windows.first?.appName
        model.appIcon = windows.first?.appIcon
        try render(SnapFlyoutContent(geometry: geometry, model: model), geometry.size.width, geometry.size.height)
        model.hovered = .init(layoutID: layout.id, zoneID: zone.id, layout: layout, zone: zone)
        try render(SnapFlyoutContent(geometry: geometry, model: model), geometry.size.width, geometry.size.height)
    }

    func testSnapPreviewBadge() throws {
        let model = PreviewBadgeModel()
        model.name = "Editor"
        model.icon = SlabMark.menuBarImage()
        try render(PreviewBadge(model: model), 180, 120)
    }

    func testLayoutDemo() throws {
        try render(LayoutDemoView().environment(\._accessibilityReduceMotion, true), 400, 250)
    }

    func testMarkAndMenuBarTemplate() throws {
        try render(SlabMark(size: 48), 48, 48, bitmap: true)
        let image = SlabMark.menuBarImage()
        XCTAssertTrue(image.isTemplate)
        XCTAssertEqual(image.size, NSSize(width: 19, height: 14))
        XCTAssertFalse(try XCTUnwrap(image.tiffRepresentation).isEmpty)
    }

    func testGlyphsAndIcons() throws {
        let layout = try XCTUnwrap(builtInLayouts.first { $0.zones.count > 1 })
        let zone = try XCTUnwrap(layout.zones.first)
        try render(LayoutGlyph(zones: layout.zones, highlightedZone: zone.id), 100, 60, bitmap: true)
        try render(RegionGlyph(unitRect: zone.unitRect), 60, 40, bitmap: true)
        try render(KeyCap(text: "⌥"), 24, 20, bitmap: true)
        try render(AppIconView(icon: nil), 20, 20, bitmap: true)
        try render(AppIconView(icon: SlabMark.menuBarImage()), 20, 20, bitmap: true)
    }
}
