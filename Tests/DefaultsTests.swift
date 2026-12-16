import XCTest
import Foundation
@testable import Slab

final class DefaultsTests: XCTestCase {
    private let defaults = UserDefaults.standard
    private let keys = [
        "isFirstLaunch", "snapOnDragEnabled", "hotZoneThreshold", Defaults.automationEnabledKey,
        "cycleSizesOnRepeat", "restoreSizeOnDragOut", "windowGap", "customLayouts"
    ]
    private var previousValues: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        // Save the persistent values only. An inherited value must not become
        // a new override in the hosted Slab app after the test.
        let domain = Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let persisted = defaults.persistentDomain(forName: domain) ?? [:]
        previousValues = persisted.filter { keys.contains($0.key) }
        for key in keys {
            defaults.removeObject(forKey: key)
        }
    }

    override func tearDown() {
        for key in keys {
            if let value = previousValues[key] {
                defaults.set(value, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
        super.tearDown()
    }

    func testFirstLaunchDefaultsToTrueAndCanBeTurnedOff() {
        XCTAssertTrue(Defaults.isFirstLaunch)
        Defaults.isFirstLaunch = false
        XCTAssertFalse(Defaults.isFirstLaunch)
    }

    func testDragSnapDefaultsToTrueAndHonorsFalse() {
        XCTAssertTrue(Defaults.snapOnDragEnabled)
        Defaults.snapOnDragEnabled = false
        XCTAssertFalse(Defaults.snapOnDragEnabled)
    }

    func testCycleOnRepeatDefaultsToTrueAndHonorsFalse() {
        XCTAssertTrue(Defaults.cycleSizesOnRepeat)
        Defaults.cycleSizesOnRepeat = false
        XCTAssertFalse(Defaults.cycleSizesOnRepeat)
    }

    func testRestoreOnDragOutDefaultsToTrueAndHonorsFalse() {
        XCTAssertTrue(Defaults.restoreSizeOnDragOut)
        Defaults.restoreSizeOnDragOut = false
        XCTAssertFalse(Defaults.restoreSizeOnDragOut)
    }

    func testAutomationDefaultsToOffAndHonorsExplicitOptIn() {
        XCTAssertFalse(Defaults.automationEnabled)
        Defaults.automationEnabled = true
        XCTAssertTrue(Defaults.automationEnabled)
    }

    func testMissingHotZoneThresholdUsesLowerBound() {
        XCTAssertEqual(Defaults.hotZoneThreshold, 20)
    }

    func testHotZoneThresholdClampsValuesBeforeStoring() {
        for (input, expected) in [(CGFloat(-100), 20.0), (29.5, 29.5), (120, 48)] {
            Defaults.hotZoneThreshold = input
            XCTAssertEqual(defaults.double(forKey: "hotZoneThreshold"), expected)
        }
    }

    func testHotZoneThresholdClampsOldStoredValuesOnRead() {
        for (stored, expected) in [(0.0, CGFloat(20)), (19.5, 20), (33.25, 33.25), (67, 48)] {
            defaults.set(stored, forKey: "hotZoneThreshold")
            XCTAssertEqual(Defaults.hotZoneThreshold, expected)
        }
    }

    func testHotZoneThresholdReplacesNonfiniteWritesWithMinimum() {
        for value in [CGFloat.nan, .infinity, -.infinity] {
            Defaults.hotZoneThreshold = value
            XCTAssertEqual(defaults.double(forKey: "hotZoneThreshold"), 20)
        }
    }

    func testMissingWindowGapDefaultsToZero() {
        XCTAssertEqual(Defaults.windowGap, 0)
    }

    func testWindowGapClampsValuesBeforeStoring() {
        for (input, expected) in [(CGFloat(-5), 0.0), (20.25, 20.25), (80, 40)] {
            Defaults.windowGap = input
            XCTAssertEqual(defaults.double(forKey: "windowGap"), expected)
        }
    }

    func testWindowGapClampsOldStoredValuesOnRead() {
        for (stored, expected) in [(-30.0, CGFloat(0)), (19.5, 19.5), (74, 40)] {
            defaults.set(stored, forKey: "windowGap")
            XCTAssertEqual(Defaults.windowGap, expected)
        }
    }

    func testWindowGapReplacesNonfiniteWritesWithMinimum() {
        for value in [CGFloat.nan, .infinity, -.infinity] {
            Defaults.windowGap = value
            XCTAssertEqual(defaults.double(forKey: "windowGap"), 0)
        }
    }

    func testMissingOrCorruptCustomLayoutsReadAsEmpty() {
        XCTAssertTrue(Defaults.customLayouts.isEmpty)
        defaults.set(Data("invalid json".utf8), forKey: "customLayouts")
        XCTAssertTrue(Defaults.customLayouts.isEmpty)
    }

    func testExportAndImportRestoreAllConfigFields() throws {
        let layout = CustomLayout(id: "desk", name: "Writing", icon: "sidebar.right", zones: MainSidebar().zones)
        Defaults.hotZoneThreshold = 35
        Defaults.snapOnDragEnabled = false
        Defaults.windowGap = 16
        Defaults.cycleSizesOnRepeat = false
        Defaults.restoreSizeOnDragOut = false
        Defaults.customLayouts = [layout]

        try withConfigURL { url in
            try Defaults.exportConfig(to: url)
            Defaults.hotZoneThreshold = 20
            Defaults.snapOnDragEnabled = true
            Defaults.windowGap = 0
            Defaults.cycleSizesOnRepeat = true
            Defaults.restoreSizeOnDragOut = true
            Defaults.customLayouts = []
            try Defaults.importConfig(from: url)
        }

        XCTAssertEqual(Defaults.hotZoneThreshold, 35)
        XCTAssertFalse(Defaults.snapOnDragEnabled)
        XCTAssertEqual(Defaults.windowGap, 16)
        XCTAssertFalse(Defaults.cycleSizesOnRepeat)
        XCTAssertFalse(Defaults.restoreSizeOnDragOut)
        XCTAssertEqual(Defaults.customLayouts.map(\.id), [layout.id])
        XCTAssertEqual(Defaults.customLayouts.first?.name, layout.name)
        XCTAssertEqual(Defaults.customLayouts.first?.icon, layout.icon)
        XCTAssertEqual(Defaults.customLayouts.first?.zones, layout.zones)
    }

    func testLegacyConfigPreservesOptionalSettingsAndAutomationOptIn() throws {
        Defaults.windowGap = 21
        Defaults.cycleSizesOnRepeat = false
        Defaults.restoreSizeOnDragOut = false
        Defaults.automationEnabled = true
        Defaults.isFirstLaunch = false

        try withConfigURL { url in
            let json = """
            {"hotZoneThreshold":31,"snapOnDragEnabled":false,"customLayouts":[]}
            """
            try Data(json.utf8).write(to: url)
            try Defaults.importConfig(from: url)
        }

        XCTAssertEqual(Defaults.hotZoneThreshold, 31)
        XCTAssertFalse(Defaults.snapOnDragEnabled)
        XCTAssertEqual(Defaults.windowGap, 21)
        XCTAssertFalse(Defaults.cycleSizesOnRepeat)
        XCTAssertFalse(Defaults.restoreSizeOnDragOut)
        XCTAssertTrue(Defaults.automationEnabled)
        XCTAssertFalse(Defaults.isFirstLaunch)
    }

    func testImportClampsOutOfRangeThresholdAndGap() throws {
        try withConfigURL { url in
            let json = """
            {"hotZoneThreshold":90,"snapOnDragEnabled":true,"customLayouts":[],"windowGap":-5}
            """
            try Data(json.utf8).write(to: url)
            try Defaults.importConfig(from: url)
        }
        XCTAssertEqual(Defaults.hotZoneThreshold, 48)
        XCTAssertEqual(Defaults.windowGap, 0)
    }

    func testInvalidConfigLeavesExistingSettingsIntact() throws {
        Defaults.hotZoneThreshold = 30
        Defaults.snapOnDragEnabled = true
        Defaults.windowGap = 11
        try withConfigURL { url in
            let json = """
            {"hotZoneThreshold":40,"snapOnDragEnabled":false,"customLayouts":"invalid","windowGap":22}
            """
            try Data(json.utf8).write(to: url)
            XCTAssertThrowsError(try Defaults.importConfig(from: url))
        }
        XCTAssertEqual(Defaults.hotZoneThreshold, 30)
        XCTAssertTrue(Defaults.snapOnDragEnabled)
        XCTAssertEqual(Defaults.windowGap, 11)
    }

    private func withConfigURL(_ body: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let directory = try manager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                        appropriateFor: manager.temporaryDirectory, create: true)
        defer { try? manager.removeItem(at: directory) }
        try body(directory.appendingPathComponent("SlabConfig.json"))
    }
}
