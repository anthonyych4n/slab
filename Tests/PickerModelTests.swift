import XCTest
import AppKit
@testable import Slab

private func pickerWindows(_ count: Int) -> [WindowInfo] {
    (0..<count).map { index in
        WindowInfo(id: CGWindowID(index + 1), pid: pid_t(100 + index), appName: "App \(index + 1)",
                   windowTitle: "Document \(index + 1)", appBundleID: nil, appIcon: nil,
                   frame: CGRect(x: 20, y: 60, width: 300, height: 200))
    }
}

final class PickerModelTests: XCTestCase {
    private func makePicker(windows: Int = 3) -> LayoutPickerModel {
        LayoutPickerModel(builtIn: [AnyLayoutTemplate(LeftRightHalves()), AnyLayoutTemplate(QuadGrid())],
                          custom: [AnyLayoutTemplate(FullScreenLayout())], windows: pickerWindows(windows))
    }

    func testBuiltInLayoutsPrecedeCustomLayouts() {
        let model = makePicker()
        XCTAssertEqual(model.layouts.map(\.id), ["leftRight", "quad", "fullscreen"])
        XCTAssertEqual(model.step, .chooseLayout)
        XCTAssertEqual(model.highlighted, 0)
        XCTAssertNil(model.layout)
    }

    func testInvalidChoiceLeavesInitialStateAlone() {
        let model = makePicker()
        model.choose(-1)
        model.choose(model.layouts.count)
        XCTAssertEqual(model.highlighted, 0)
        XCTAssertEqual(model.step, .chooseLayout)
        XCTAssertNil(model.layout)
        XCTAssertTrue(model.assignments.isEmpty)
    }

    func testChooseSelectsFirstUnfilledZoneInReadingOrder() {
        let model = makePicker(windows: 1)
        model.choose(1)
        XCTAssertEqual(model.step, .arrange)
        XCTAssertEqual(model.highlighted, 1)
        XCTAssertEqual(model.layout?.id, "quad")
        XCTAssertEqual(model.activeZone?.id, "topRight")
        XCTAssertEqual(model.assignments, ["topLeft": model.windows[0]])
    }

    func testChooseWithAllZonesAssignedSelectsFirstZone() {
        let model = makePicker()
        model.choose(0)
        XCTAssertEqual(model.activeZone?.id, "left")
        XCTAssertEqual(model.assignments, ["left": model.windows[0], "right": model.windows[1]])
    }

    func testChooseMultiZoneLayoutWithoutWindowsStartsAtFirstZone() {
        let model = makePicker(windows: 0)
        model.choose(0)
        XCTAssertEqual(model.step, .arrange)
        XCTAssertEqual(model.activeZone?.id, "left")
        XCTAssertTrue(model.assignments.isEmpty)
    }

    func testBackPreservesHighlightAndChoosingAgainResuggestsAssignments() {
        let model = makePicker()
        model.choose(1)
        model.selectZone("topLeft")
        model.clearActiveZone()
        model.back()
        XCTAssertEqual(model.step, .chooseLayout)
        XCTAssertEqual(model.highlighted, 1)
        model.choose(model.highlighted)
        XCTAssertEqual(model.assignments["topLeft"], model.windows[0])
        XCTAssertEqual(model.activeZoneID, "bottomRight")
    }

    func testChoosingDifferentLayoutReplacesOldAssignments() {
        let model = makePicker()
        model.choose(1)
        model.back()
        model.choose(0)
        XCTAssertEqual(Set(model.assignments.keys), ["left", "right"])
        XCTAssertNil(model.assignments["topLeft"])
    }

    func testAssignSwapsTheOccupantsOfTwoFilledZones() {
        let model = makePicker()
        model.choose(0)
        model.assign(model.windows[1])
        XCTAssertEqual(model.assignments, ["left": model.windows[1], "right": model.windows[0]])
        XCTAssertEqual(model.activeZoneID, "left")
    }

    func testMovingAssignedWindowIntoEmptyZoneClearsItsOldZone() {
        let model = makePicker(windows: 1)
        model.choose(0)
        model.assign(model.windows[0])
        XCTAssertEqual(model.assignments, ["right": model.windows[0]])
        XCTAssertEqual(model.activeZoneID, "left")
    }

    func testAssignAdvancesPastFilledZonesAndWrapsToAnEmptyZone() {
        let model = makePicker(windows: 4)
        model.choose(1)
        model.selectZone("topLeft")
        model.clearActiveZone()
        model.selectZone("bottomRight")
        model.assign(model.windows[3])
        XCTAssertEqual(model.activeZoneID, "topLeft")
        XCTAssertEqual(model.assignments["bottomRight"], model.windows[3])
    }

    func testReplacingOccupantWithUnassignedWindowLeavesOldWindowUnassigned() {
        let model = makePicker()
        model.choose(0)
        model.assign(model.windows[2])
        XCTAssertNil(model.zoneLabel(for: model.windows[0]))
        XCTAssertEqual(model.zoneLabel(for: model.windows[2]), "Left")
        XCTAssertEqual(model.assignments["right"], model.windows[1])
    }

    func testAssignWithoutActiveZoneLeavesAssignmentsAlone() {
        let model = makePicker()
        model.assign(model.windows[0])
        XCTAssertTrue(model.assignments.isEmpty)
        XCTAssertNil(model.activeZone)
    }

    func testSelectAndClearAffectOnlyTheSelectedZone() {
        let model = makePicker()
        model.choose(0)
        model.selectZone("right")
        XCTAssertEqual(model.activeZone?.label, "Right")
        model.clearActiveZone()
        model.clearActiveZone()
        XCTAssertEqual(model.assignments, ["left": model.windows[0]])
        XCTAssertEqual(model.activeZoneID, "right")
    }

    func testApplyReturnsOnlyAssignedPairsInLayoutOrder() {
        let model = makePicker(windows: 4)
        var layouts: [String] = []
        var zoneIDs: [String] = []
        var windowIDs: [CGWindowID] = []
        model.onApply = { layout, pairs in
            layouts.append(layout.id)
            zoneIDs = pairs.map { $0.0.id }
            windowIDs = pairs.map { $0.1.id }
        }
        model.choose(1)
        model.selectZone("topRight")
        model.assign(model.windows[3])
        model.selectZone("bottomRight")
        model.clearActiveZone()
        model.apply()
        XCTAssertEqual(layouts, ["quad"])
        XCTAssertEqual(zoneIDs, ["topLeft", "topRight", "bottomLeft"])
        XCTAssertEqual(windowIDs, [1, 4, 3])
    }

    func testApplyWithoutSelectedLayoutOrAssignmentsDoesNotCallBack() {
        let model = makePicker(windows: 0)
        model.onApply = { _, _ in XCTFail("No window should be applied") }
        model.apply()
        model.choose(0)
        model.apply()
    }

    func testSingleZoneAppliesFrontmostWindowImmediately() {
        let model = makePicker()
        var applied: [CGWindowID] = []
        model.onApply = { layout, pairs in
            XCTAssertEqual(layout.id, "fullscreen")
            XCTAssertEqual(pairs.map { $0.0.id }, ["full"])
            applied += pairs.map { $0.1.id }
        }
        model.choose(2)
        XCTAssertEqual(applied, [model.windows[0].id])
        XCTAssertEqual(model.step, .chooseLayout)
        XCTAssertEqual(model.highlighted, 2)
    }

    func testSingleZoneWithoutWindowsDoesNotCallBack() {
        let model = makePicker(windows: 0)
        model.onApply = { _, _ in XCTFail("No front window exists") }
        model.choose(2)
        XCTAssertEqual(model.step, .chooseLayout)
    }

    func testLargestZoneGetsFrontmostWindowRegardlessOfPosition() {
        let layout = AnyLayoutTemplate(TwoLeftMainRight())
        let windows = pickerWindows(4)
        let result = LayoutPickerModel.suggestedAssignments(for: layout, windows: windows)
        XCTAssertEqual(result, ["main": windows[0], "topLeft": windows[1], "bottomLeft": windows[2]])
    }

    func testEqualAreasBreakTiesByReadingOrderRegardlessOfInputOrder() {
        let layout = AnyLayoutTemplate(CustomLayout(id: "reversed", name: "Reversed", zones: QuadGrid().zones.reversed()))
        let windows = pickerWindows(2)
        let result = LayoutPickerModel.suggestedAssignments(for: layout, windows: windows)
        XCTAssertEqual(result, ["topLeft": windows[0], "topRight": windows[1]])
    }

    func testReadingOrderUsesTopEdgesAndThenMovesLeftToRight() {
        let zones = TwoLeftMainRight().zones.reversed()
        XCTAssertEqual(LayoutPickerModel.readingOrder(Array(zones)).map(\.id), ["topLeft", "main", "bottomLeft"])
    }

    func testReadingOrderTreatsNearAlignedTopEdgesAsOneRow() {
        let left = LayoutZone(id: "left", label: "Left", unitRect: CGRect(x: 0, y: 0.5, width: 0.5, height: 0.4995))
        let right = QuadGrid().zones[1]
        XCTAssertEqual(LayoutPickerModel.readingOrder([right, left]).map(\.id), ["left", "topRight"])
    }
}

final class PickerKeyboardTests: XCTestCase {
    private enum Key: UInt16 {
        case first = 18, second = 19, zero = 29, ninth = 25
        case w = 13, a = 0, returnKey = 36, tab = 48, space = 49, delete = 51, escape = 53
        case enter = 76, forwardDelete = 117, left = 123, right = 124, down = 125, up = 126

        var characters: String {
            switch self {
            case .first: return "1"
            case .second: return "2"
            case .zero: return "0"
            case .ninth: return "9"
            case .w: return "w"
            case .a: return "a"
            case .returnKey: return "\r"
            case .enter: return "\u{3}"
            case .tab: return "\t"
            case .space: return " "
            case .delete: return "\u{7f}"
            case .escape: return "\u{1b}"
            case .forwardDelete: return "\u{f728}"
            case .left: return "\u{f702}"
            case .right: return "\u{f703}"
            case .down: return "\u{f701}"
            case .up: return "\u{f700}"
            }
        }
    }

    private func makePicker(arranging: Bool = false, windows: Int = 4) -> LayoutPickerModel {
        let model = LayoutPickerModel(builtIn: [AnyLayoutTemplate(QuadGrid())] + builtInLayouts,
                                      custom: [], windows: pickerWindows(windows))
        if arranging { model.choose(0) }
        return model
    }

    private func press(_ key: Key, on model: LayoutPickerModel, modifiers: NSEvent.ModifierFlags = [],
                       file: StaticString = #filePath, line: UInt = #line) throws -> Bool {
        let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                                                   windowNumber: 0, context: nil, characters: key.characters,
                                                   charactersIgnoringModifiers: key.characters, isARepeat: false, keyCode: key.rawValue),
                                   file: file, line: line)
        return model.handleKey(event)
    }

    func testChooseDigitsUseOneBasedIndices() {
        let model = makePicker()
        XCTAssertTrue(try press(.second, on: model))
        XCTAssertEqual(model.highlighted, 1)
        XCTAssertEqual(model.layout?.id, "leftRight")
    }

    func testChooseHandlesNinthDigit() {
        let model = makePicker()
        XCTAssertTrue(try press(.ninth, on: model))
        XCTAssertEqual(model.highlighted, 8)
        XCTAssertEqual(model.layout?.id, model.layouts[8].id)
    }

    func testChooseRejectsZeroAndUnrelatedLetters() {
        let model = makePicker()
        XCTAssertFalse(try press(.zero, on: model))
        XCTAssertFalse(try press(.a, on: model))
        XCTAssertEqual(model.step, .chooseLayout)
    }

    func testChooseHorizontalArrowsMoveByOneAndStopAtEnds() {
        let model = makePicker()
        XCTAssertTrue(try press(.left, on: model))
        XCTAssertEqual(model.highlighted, 0)
        XCTAssertTrue(try press(.right, on: model))
        XCTAssertEqual(model.highlighted, 1)
        XCTAssertTrue(try press(.left, on: model))
        XCTAssertEqual(model.highlighted, 0)
        model.highlighted = model.layouts.count - 1
        XCTAssertTrue(try press(.right, on: model))
        XCTAssertEqual(model.highlighted, model.layouts.count - 1)
    }

    func testChooseVerticalArrowsMoveByOneGridRowAndStopAtEnds() {
        let model = makePicker()
        model.highlighted = 1
        XCTAssertTrue(try press(.up, on: model))
        XCTAssertEqual(model.highlighted, 1)
        XCTAssertTrue(try press(.down, on: model))
        XCTAssertEqual(model.highlighted, 5)
        XCTAssertTrue(try press(.up, on: model))
        XCTAssertEqual(model.highlighted, 1)
        model.highlighted = model.layouts.count - 1
        XCTAssertTrue(try press(.down, on: model))
        XCTAssertEqual(model.highlighted, model.layouts.count - 1)
    }

    func testChooseReturnKeypadEnterAndSpaceConfirmHighlight() {
        for key in [Key.returnKey, .enter, .space] {
            let model = makePicker()
            model.highlighted = 1
            XCTAssertTrue(try press(key, on: model))
            XCTAssertEqual(model.layout?.id, "leftRight")
            XCTAssertEqual(model.step, .arrange)
        }
    }

    func testChooseEscapeClosesPicker() {
        let model = makePicker()
        var closed = 0
        model.onClose = { closed += 1 }
        XCTAssertTrue(try press(.escape, on: model))
        XCTAssertEqual(closed, 1)
    }

    func testArrangeDigitSwapsWindows() {
        let model = makePicker(arranging: true)
        XCTAssertTrue(try press(.second, on: model))
        XCTAssertEqual(model.assignments["topLeft"], model.windows[1])
        XCTAssertEqual(model.assignments["topRight"], model.windows[0])
    }

    func testArrangeOutOfRangeDigitIsConsumedWithoutChangingAssignments() {
        let model = makePicker(arranging: true)
        let before = model.assignments
        XCTAssertTrue(try press(.ninth, on: model))
        XCTAssertEqual(model.assignments, before)
        XCTAssertEqual(model.activeZoneID, "topLeft")
    }

    func testArrangeTabAndShiftTabCycleAndWrap() {
        let model = makePicker(arranging: true)
        XCTAssertTrue(try press(.tab, on: model, modifiers: .shift))
        XCTAssertEqual(model.activeZoneID, "bottomRight")
        XCTAssertTrue(try press(.tab, on: model))
        XCTAssertEqual(model.activeZoneID, "topLeft")
        XCTAssertTrue(try press(.tab, on: model))
        XCTAssertEqual(model.activeZoneID, "topRight")
    }

    func testArrangeArrowsCycleZonesInReadingOrder() {
        let model = makePicker(arranging: true)
        XCTAssertTrue(try press(.right, on: model))
        XCTAssertEqual(model.activeZoneID, "topRight")
        XCTAssertTrue(try press(.down, on: model))
        XCTAssertEqual(model.activeZoneID, "bottomLeft")
        XCTAssertTrue(try press(.up, on: model))
        XCTAssertEqual(model.activeZoneID, "topRight")
        XCTAssertTrue(try press(.left, on: model))
        XCTAssertEqual(model.activeZoneID, "topLeft")
    }

    func testArrangeBothDeleteKeysClearTheActiveZone() {
        for key in [Key.delete, .forwardDelete] {
            let model = makePicker(arranging: true)
            model.selectZone("bottomRight")
            XCTAssertTrue(try press(key, on: model))
            XCTAssertNil(model.assignments["bottomRight"])
            XCTAssertEqual(model.assignments.count, 3)
            XCTAssertEqual(model.activeZoneID, "bottomRight")
        }
    }

    func testArrangeReturnAndKeypadEnterApplyAssignments() {
        for key in [Key.returnKey, .enter] {
            let model = makePicker(arranging: true, windows: 1)
            var applied: [String] = []
            model.onApply = { _, pairs in applied += pairs.map { $0.0.id } }
            XCTAssertTrue(try press(key, on: model))
            XCTAssertEqual(applied, ["topLeft"])
        }
    }

    func testArrangeEscapeBacksUpWithoutClosing() {
        let model = makePicker(arranging: true)
        model.onClose = { XCTFail("Escape should return to layout selection") }
        XCTAssertTrue(try press(.escape, on: model))
        XCTAssertEqual(model.step, .chooseLayout)
    }

    func testCommandWClosesFromEitherStep() {
        for arranging in [false, true] {
            let model = makePicker(arranging: arranging)
            var closed = 0
            model.onClose = { closed += 1 }
            XCTAssertTrue(try press(.w, on: model, modifiers: .command))
            XCTAssertEqual(closed, 1)
        }
    }

    func testUnsupportedModifiersAndBareWPassThrough() {
        let model = makePicker(arranging: true)
        model.onClose = { XCTFail("Only Command-W closes") }
        XCTAssertFalse(try press(.w, on: model))
        XCTAssertFalse(try press(.w, on: model, modifiers: [.command, .option]))
        XCTAssertFalse(try press(.first, on: model, modifiers: .control))
        XCTAssertFalse(try press(.right, on: model, modifiers: .option))
        XCTAssertFalse(try press(.escape, on: model, modifiers: .command))
        XCTAssertEqual(model.activeZoneID, "topLeft")
        XCTAssertEqual(model.step, .arrange)
    }
}
