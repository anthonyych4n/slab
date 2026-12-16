// A small stand-in for XCTest so scripts/test.sh can run Tests/*.swift with
// just the Swift command-line tools. It covers the synchronous subset of the
// XCTest API the suite uses; Xcode (and CI) still run the real XCTest.

import AppKit
import Foundation

var _assertions = 0
var _failureMessages: [String] = []

func _recordFailure(_ message: String, _ file: StaticString, _ line: UInt) {
    let path = "\(file)"
    let short = path.split(separator: "/").suffix(2).joined(separator: "/")
    _failureMessages.append("\(short):\(line): \(message)")
}

struct XCTSkip: Error {
    let message: String?
    init(_ message: String? = nil) { self.message = message }
}

struct _XCTUnwrapError: Error {}

class XCTestCase {
    private var teardownBlocks: [() -> Void] = []

    required init() {}

    func setUp() {}
    func tearDown() {}
    func setUpWithError() throws {}
    func tearDownWithError() throws {}

    func addTeardownBlock(_ block: @escaping () -> Void) {
        teardownBlocks.append(block)
    }

    func _runTeardownBlocks() {
        while let block = teardownBlocks.popLast() { block() }
    }

    func expectation(description: String) -> XCTestExpectation {
        XCTestExpectation(description: description)
    }

    /// Spins the main run loop until every expectation is fulfilled or the
    /// timeout passes, which is enough for work hopping through main.
    func wait(for expectations: [XCTestExpectation], timeout: TimeInterval,
              file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(timeout)
        while expectations.contains(where: { !$0.isFulfilled }) && Date() < deadline {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.005))
        }
        for exp in expectations where !exp.isFulfilled {
            _recordFailure("Unfulfilled expectation: \(exp.expectationDescription)", file, line)
        }
    }
}

final class XCTestExpectation {
    let expectationDescription: String
    var expectedFulfillmentCount = 1
    private var count = 0
    var isFulfilled: Bool { count >= expectedFulfillmentCount }

    init(description: String) { expectationDescription = description }
    func fulfill() { count += 1 }
}

private func describe(_ message: @autoclosure () -> String) -> String {
    let m = message()
    return m.isEmpty ? "" : " — \(m)"
}

func XCTFail(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    _recordFailure("XCTFail\(describe(message))", file, line)
}

func XCTAssert(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "",
               file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(try expression(), message(), file: file, line: line)
}

func XCTAssertTrue(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "",
                   file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        if try !expression() { _recordFailure("XCTAssertTrue failed\(describe(message()))", file, line) }
    } catch {
        _recordFailure("XCTAssertTrue threw \(error)\(describe(message()))", file, line)
    }
}

func XCTAssertFalse(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "",
                    file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        if try expression() { _recordFailure("XCTAssertFalse failed\(describe(message()))", file, line) }
    } catch {
        _recordFailure("XCTAssertFalse threw \(error)\(describe(message()))", file, line)
    }
}

func XCTAssertEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T,
                                  _ message: @autoclosure () -> String = "",
                                  file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        let x = try a(), y = try b()
        if x != y { _recordFailure("XCTAssertEqual failed: (\(x)) is not equal to (\(y))\(describe(message()))", file, line) }
    } catch {
        _recordFailure("XCTAssertEqual threw \(error)\(describe(message()))", file, line)
    }
}

func XCTAssertEqual<T: FloatingPoint>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T,
                                      accuracy: T, _ message: @autoclosure () -> String = "",
                                      file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        let x = try a(), y = try b()
        if x != y && !(abs(x - y) <= accuracy) {
            _recordFailure("XCTAssertEqual failed: (\(x)) is not equal to (\(y)) +/- (\(accuracy))\(describe(message()))", file, line)
        }
    } catch {
        _recordFailure("XCTAssertEqual threw \(error)\(describe(message()))", file, line)
    }
}

func XCTAssertNotEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T,
                                     _ message: @autoclosure () -> String = "",
                                     file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        let x = try a(), y = try b()
        if x == y { _recordFailure("XCTAssertNotEqual failed: (\(x)) is equal to (\(y))\(describe(message()))", file, line) }
    } catch {
        _recordFailure("XCTAssertNotEqual threw \(error)\(describe(message()))", file, line)
    }
}

func XCTAssertNil(_ expression: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "",
                  file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        if let value = try expression() { _recordFailure("XCTAssertNil failed: \"\(value)\"\(describe(message()))", file, line) }
    } catch {
        _recordFailure("XCTAssertNil threw \(error)\(describe(message()))", file, line)
    }
}

func XCTAssertNotNil(_ expression: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "",
                     file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        if try expression() == nil { _recordFailure("XCTAssertNotNil failed\(describe(message()))", file, line) }
    } catch {
        _recordFailure("XCTAssertNotNil threw \(error)\(describe(message()))", file, line)
    }
}

func XCTAssertIdentical(_ a: @autoclosure () throws -> AnyObject?, _ b: @autoclosure () throws -> AnyObject?,
                        _ message: @autoclosure () -> String = "",
                        file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        if try a() !== b() { _recordFailure("XCTAssertIdentical failed\(describe(message()))", file, line) }
    } catch {
        _recordFailure("XCTAssertIdentical threw \(error)\(describe(message()))", file, line)
    }
}

private func _compare<T: Comparable>(_ name: String, _ a: () throws -> T, _ b: () throws -> T,
                                     _ holds: (T, T) -> Bool, _ symbol: String,
                                     _ message: () -> String, _ file: StaticString, _ line: UInt) {
    _assertions += 1
    do {
        let x = try a(), y = try b()
        if !holds(x, y) { _recordFailure("\(name) failed: (\(x)) is not \(symbol) (\(y))\(describe(message()))", file, line) }
    } catch {
        _recordFailure("\(name) threw \(error)\(describe(message()))", file, line)
    }
}

func XCTAssertGreaterThan<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T,
                                         _ message: @autoclosure () -> String = "",
                                         file: StaticString = #filePath, line: UInt = #line) {
    _compare("XCTAssertGreaterThan", a, b, { $0 > $1 }, ">", message, file, line)
}

func XCTAssertGreaterThanOrEqual<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T,
                                                _ message: @autoclosure () -> String = "",
                                                file: StaticString = #filePath, line: UInt = #line) {
    _compare("XCTAssertGreaterThanOrEqual", a, b, { $0 >= $1 }, ">=", message, file, line)
}

func XCTAssertLessThan<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T,
                                      _ message: @autoclosure () -> String = "",
                                      file: StaticString = #filePath, line: UInt = #line) {
    _compare("XCTAssertLessThan", a, b, { $0 < $1 }, "<", message, file, line)
}

func XCTAssertLessThanOrEqual<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T,
                                             _ message: @autoclosure () -> String = "",
                                             file: StaticString = #filePath, line: UInt = #line) {
    _compare("XCTAssertLessThanOrEqual", a, b, { $0 <= $1 }, "<=", message, file, line)
}

func XCTAssertThrowsError<T>(_ expression: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "",
                             file: StaticString = #filePath, line: UInt = #line,
                             _ errorHandler: (_ error: Error) -> Void = { _ in }) {
    _assertions += 1
    do {
        _ = try expression()
        _recordFailure("XCTAssertThrowsError failed: did not throw\(describe(message()))", file, line)
    } catch {
        errorHandler(error)
    }
}

func XCTAssertNoThrow<T>(_ expression: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "",
                         file: StaticString = #filePath, line: UInt = #line) {
    _assertions += 1
    do {
        _ = try expression()
    } catch {
        _recordFailure("XCTAssertNoThrow failed: threw \(error)\(describe(message()))", file, line)
    }
}

func XCTUnwrap<T>(_ expression: @autoclosure () throws -> T?, _ message: @autoclosure () -> String = "",
                  file: StaticString = #filePath, line: UInt = #line) throws -> T {
    _assertions += 1
    guard let value = try expression() else {
        _recordFailure("XCTUnwrap failed: expected non-nil value\(describe(message()))", file, line)
        throw _XCTUnwrapError()
    }
    return value
}

// MARK: - Runner

var _passed = 0
var _failedTests: [String] = []
var _skipped = 0

func _run<T: XCTestCase>(_ type: T.Type, _ name: String, _ body: (T) throws -> Void) {
    let id = "\(T.self).\(name)"
    let before = _failureMessages.count
    let start = Date()
    let test = type.init()
    var skipReason: String?
    do {
        try test.setUpWithError()
        test.setUp()
        try body(test)
    } catch let skip as XCTSkip {
        skipReason = skip.message ?? "skipped"
    } catch is _XCTUnwrapError {
        // Already recorded by XCTUnwrap.
    } catch {
        _recordFailure("Test threw \(error)", #filePath, #line)
    }
    test.tearDown()
    do { try test.tearDownWithError() } catch { _recordFailure("tearDown threw \(error)", #filePath, #line) }
    test._runTeardownBlocks()

    let ms = Int(Date().timeIntervalSince(start) * 1000)
    if let skipReason, _failureMessages.count == before {
        _skipped += 1
        print("  ○ \(id) (skipped: \(skipReason))")
    } else if _failureMessages.count == before {
        _passed += 1
        print("  ✓ \(id) (\(ms) ms)")
    } else {
        _failedTests.append(id)
        print("  ✗ \(id)")
        for message in _failureMessages[before...] { print("      \(message)") }
    }
}

func _finish() -> Never {
    print("")
    print("\(_passed + _failedTests.count + _skipped) tests, \(_assertions) assertions: "
          + "\(_passed) passed, \(_failedTests.count) failed, \(_skipped) skipped")
    if !_failedTests.isEmpty {
        print("Failed:")
        for id in _failedTests { print("  \(id)") }
    }
    if _passed + _failedTests.count == 0 {
        print("No tests ran. Check the filter and test discovery.")
        exit(1)
    }
    exit(_failedTests.isEmpty ? 0 : 1)
}
