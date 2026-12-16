import CoreGraphics
import Darwin
import Foundation
import XCTest
@testable import Slab

final class AutomationEdgeTests: XCTestCase {
    private let server = MCPServer(version: "test") { request in
        XCTFail("Unexpected forwarding of \(request.method)")
        throw AutomationError.unavailable
    }

    private func reply(_ data: Data, from source: MCPServer? = nil) throws -> JSONObject {
        let encoded = try XCTUnwrap((source ?? server).reply(to: data))
        return try XCTUnwrap(AutomationJSON.decode(encoded) as? JSONObject)
    }

    private func request(_ method: String, _ params: Any) throws -> Data {
        try AutomationJSON.encode(["jsonrpc": "2.0", "id": "edge", "method": method, "params": params])
    }

    private func checkError(_ data: Data, _ code: Int, identified: Bool = false) throws {
        let response = try reply(data)
        XCTAssertEqual(response["jsonrpc"] as? String, "2.0")
        XCTAssertNil(response["result"])
        if identified {
            XCTAssertEqual(response["id"] as? String, "edge")
        } else {
            XCTAssertTrue(response["id"] is NSNull)
        }
        let error = try XCTUnwrap(response["error"] as? JSONObject)
        XCTAssertEqual(error["code"] as? Int, code)
        XCTAssertFalse(try XCTUnwrap(error["message"] as? String).isEmpty)
    }

    func testParseErrorsAndInvalidEnvelopes() throws {
        for text in ["", "{", "not JSON"] {
            try checkError(Data(text.utf8), -32700)
        }
        for text in ["null", "1", "[]", "{}", #"{"jsonrpc":"1.0","method":"ping"}"#, #"{"jsonrpc":"2.0","method":42}"#] {
            try checkError(Data(text.utf8), -32600)
        }
        for id: Any in [NSNull(), false, 1.5, ["nested"]] {
            try checkError(AutomationJSON.encode(["jsonrpc": "2.0", "method": "ping", "id": id]), -32600)
        }
    }

    func testNoIDNeverDispatchesOrReplies() throws {
        for method in ["ping", "future/method", "tools/call", "notifications/cancelled"] {
            let notification: JSONObject = ["jsonrpc": "2.0", "method": method, "params": ["name": "list_windows"]]
            XCTAssertNil(server.reply(to: try AutomationJSON.encode(notification)))
        }
    }

    func testMethodAndParameterErrorsEchoStringID() throws {
        try checkError(request("tools/delete", [:]), -32601, identified: true)
        try checkError(request("ping", []), -32602, identified: true)
        for params: JSONObject in [[:], ["protocolVersion": 1]] {
            try checkError(request("initialize", params), -32602, identified: true)
        }
        for params: JSONObject in [[:], ["name": false], ["name": "list_windows", "arguments": []]] {
            try checkError(request("tools/call", params), -32602, identified: true)
        }
    }

    func testOnlyLegacyProtocolEnablesBatches() throws {
        let batch = Data(#"[{"jsonrpc":"2.0","method":"ping"}]"#.utf8)
        try checkError(batch, -32600)
        _ = try reply(request("initialize", ["protocolVersion": "2025-03-26"]))
        XCTAssertNil(server.reply(to: batch))
        try checkError(Data("[]".utf8), -32600)
        let response = try reply(request("initialize", ["protocolVersion": "2099-01-01"]))
        XCTAssertEqual((response["result"] as? JSONObject)?["protocolVersion"] as? String, "2025-06-18")
        try checkError(batch, -32600)
    }

    private func reject(_ tool: AutomationTool, _ arguments: JSONObject) throws {
        let data = try request("tools/call", ["name": tool.rawValue, "arguments": arguments] as JSONObject)
        let result = try XCTUnwrap(reply(data)["result"] as? JSONObject)
        XCTAssertEqual(result["isError"] as? Bool, true, "\(tool) \(arguments)")
        let text = try XCTUnwrap((result["content"] as? [JSONObject])?.first?["text"] as? String)
        XCTAssertFalse(text.isEmpty)
    }

    func testEveryToolRejectsUnknownKeysAndRequiredInputsCannotBeOmitted() throws {
        let valid: [AutomationTool: JSONObject] = [
            .listWindows: [:], .listDisplays: [:], .listLayouts: [:],
            .focusWindow: ["window_id": 1], .snapWindow: ["app": "Test", "position": "maximize"],
            .applyLayout: ["layout": "quad", "assignments": [["zone": "topLeft", "app": "Test"]]],
            .openApp: ["app": "Test"], .openURL: ["url": "https://example.org"]
        ]
        for tool in AutomationTool.allCases {
            var args = try XCTUnwrap(valid[tool])
            XCTAssertNoThrow(try AutomationCommand(tool: tool, params: args))
            for key in args.keys {
                var missing = args
                missing.removeValue(forKey: key)
                try reject(tool, missing)
                try reject(tool, args.merging([key: false]) { _, new in new })
            }
            args["extra"] = true
            try reject(tool, args)
        }
    }

    func testSelectorsAndDisplayBoundaries() throws {
        for id: Any in [0, "1", NSNull(), UInt64(UInt32.max) + 1] {
            try reject(.focusWindow, ["window_id": id])
        }
        for args: JSONObject in [["app": "  "], ["title_contains": "Test"], ["app": "A", "title_contains": 1], ["app": "A", "window_id": 12]] {
            try reject(.focusWindow, args)
        }
        for display: Any in ["0", "+1", "4294967296", 1.25, -1] {
            try reject(.snapWindow, ["window_id": 1, "position": "maximize", "display": display])
        }
        let args: JSONObject = ["window_id": UInt32.max, "position": "center", "display": "4294967295"]
        guard case .snapWindow(.id(let id), .position(.center), .id(let display)?) = try AutomationCommand(tool: .snapWindow, params: args) else {
            return XCTFail("Expected numeric IDs")
        }
        XCTAssertEqual(id, UInt32.max)
        XCTAssertEqual(display, UInt32.max)
    }

    func testOpenToolsRejectMalformedPlacementAndNonWebURLs() throws {
        for url in ["FILE:///tmp/a", "javascript:void(0)", "data:text/plain,hello", "ftp://example.org", "https://"] {
            try reject(.openURL, ["url": url])
        }
        for placement: JSONObject in [["position": "unknown"], ["layout": "quad"], ["zone": "left"], ["display": "previous"],
                                      ["layout": "quad", "zone": 2], ["layout": " ", "zone": "left"]] {
            try reject(.openURL, placement.merging(["url": "https://example.org"]) { _, new in new })
            try reject(.openApp, placement.merging(["app": "Test"]) { _, new in new })
        }
    }

    func testInvalidNestedAssignments() throws {
        for item: JSONObject in [["zone": "a"], ["app": "Test"], ["zone": false, "window_id": 1], ["zone": "a", "window_id": "1"],
                                 ["zone": "a", "app": "Test", "title_contains": "x"], ["zone": "a", "app": "Test", "window_id": 1]] {
            try reject(.applyLayout, ["layout": "quad", "assignments": [item]])
        }
    }

    func testUnknownLayoutAndZoneErrorsFromAppReachCaller() throws {
        // Only the app knows the user's custom layouts. The bridge must forward names unchanged.
        for (layout, zone, message) in [("absent", "left", "Unknown layout"), ("leftRight", "absent", "Unknown zone")] {
            let backend = MCPServer(version: "test") { call in
                XCTAssertEqual(call.params["layout"] as? String, layout)
                XCTAssertEqual(call.params["zone"] as? String, zone)
                return AutomationResponse(id: call.id, outcome: .failure(AutomationError(message)))
            }
            let args: JSONObject = ["window_id": 2, "layout": layout, "zone": zone]
            let data = try request("tools/call", ["name": "snap_window", "arguments": args] as JSONObject)
            let result = try XCTUnwrap(reply(data, from: backend)["result"] as? JSONObject)
            XCTAssertEqual(result["isError"] as? Bool, true)
            XCTAssertEqual((result["content"] as? [JSONObject])?.first?["text"] as? String, message)
        }
    }

    func testWireRoundTripsPreserveNestedUnicodeNullAndEscapes() throws {
        let id = "🪟\n\"id\""
        let params: JSONObject = ["layout": "分割", "assignments": [["zone": "a", "app": "A\\B"]]]
        let call = AutomationRequest(id: id, method: "apply_layout", params: params)
        let encoded = try AutomationJSON.encode(call.json)
        XCTAssertFalse(encoded.contains(10))
        let decoded = try AutomationRequest(json: XCTUnwrap(AutomationJSON.decode(encoded) as? JSONObject))
        XCTAssertEqual(try AutomationJSON.encode(decoded.json), encoded)
        for outcome: Result<Any, AutomationError> in [.success(NSNull()), .success([params]), .failure(AutomationError(id))] {
            let data = try AutomationJSON.encode(AutomationResponse(id: id, outcome: outcome).json)
            let response = try AutomationResponse(json: XCTUnwrap(AutomationJSON.decode(data) as? JSONObject))
            XCTAssertEqual(try AutomationJSON.encode(response.json), data)
        }
        for invalid: JSONObject in [[:], ["id": false, "result": 1], ["id": id], ["id": id, "error": ["message": 2]]] {
            XCTAssertThrowsError(try AutomationResponse(json: invalid))
        }
    }

    func testPublishedSchemasDeclareAllRequiredProperties() throws {
        let result = try XCTUnwrap(reply(request("tools/list", [:]))["result"] as? JSONObject)
        let tools = try XCTUnwrap(result["tools"] as? [JSONObject])
        XCTAssertEqual(tools.count, AutomationTool.allCases.count)
        for tool in tools {
            XCTAssertFalse(try XCTUnwrap(tool["name"] as? String).isEmpty)
            XCTAssertFalse(try XCTUnwrap(tool["description"] as? String).isEmpty)
            try checkSchema(XCTUnwrap(tool["inputSchema"] as? JSONObject))
        }
    }

    private func checkSchema(_ schema: JSONObject, parentKeys: Set<String>? = nil) throws {
        var keys = parentKeys ?? []
        if parentKeys == nil {
            XCTAssertEqual(schema["type"] as? String, "object")
            XCTAssertEqual(schema["additionalProperties"] as? Bool, false)
            let properties = try XCTUnwrap(schema["properties"] as? JSONObject)
            keys = Set(properties.keys)
            if let assignments = properties["assignments"] as? JSONObject {
                try checkSchema(XCTUnwrap(assignments["items"] as? JSONObject))
            }
        }
        if let required = schema["required"] {
            XCTAssertTrue(Set(try XCTUnwrap(required as? [String])).isSubset(of: keys))
        }
        for key in ["allOf", "oneOf", "anyOf"] {
            if let children = schema[key] {
                for child in try XCTUnwrap(children as? [JSONObject]) { try checkSchema(child, parentKeys: keys) }
            }
        }
        if let excluded = schema["not"] as? JSONObject { try checkSchema(excluded, parentKeys: keys) }
    }
}

extension AutomationEdgeTests {
    func testEveryPositionInBothOrientations() throws {
        let fixed: [AutomationPosition: CGRect] = [
            .leftHalf: CGRect(x: 0, y: 0, width: 0.5, height: 1),
            .rightHalf: CGRect(x: 0.5, y: 0, width: 0.5, height: 1),
            .topHalf: CGRect(x: 0, y: 0.5, width: 1, height: 0.5),
            .bottomHalf: CGRect(x: 0, y: 0, width: 1, height: 0.5),
            .topLeft: CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5),
            .topRight: CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
            .bottomLeft: CGRect(x: 0, y: 0, width: 0.5, height: 0.5),
            .bottomRight: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5),
            .maximize: CGRect(x: 0, y: 0, width: 1, height: 1),
            .almostMaximize: CGRect(x: 0.05, y: 0.05, width: 0.9, height: 0.9)
        ]
        let thirds: [AutomationPosition: (column: CGFloat, row: CGFloat, span: CGFloat)] = [
            .firstThird: (0, 2, 1), .centerThird: (1, 1, 1), .lastThird: (2, 0, 1),
            .firstTwoThirds: (0, 1, 2), .lastTwoThirds: (1, 0, 2)
        ]
        XCTAssertEqual(Set(fixed.keys).union(thirds.keys).union([.center]), Set(AutomationPosition.allCases))
        for portrait in [false, true] {
            XCTAssertNil(AutomationPosition.center.unitRect(portrait: portrait))
            for (position, rect) in fixed { XCTAssertEqual(position.unitRect(portrait: portrait), rect, position.rawValue) }
            for (position, expected) in thirds {
                let rect = try XCTUnwrap(position.unitRect(portrait: portrait))
                XCTAssertEqual(rect.minX, portrait ? 0 : expected.column / 3, accuracy: 1e-12)
                XCTAssertEqual(rect.minY, portrait ? expected.row / 3 : 0, accuracy: 1e-12)
                XCTAssertEqual(rect.width, portrait ? 1 : expected.span / 3, accuracy: 1e-12)
                XCTAssertEqual(rect.height, portrait ? expected.span / 3 : 1, accuracy: 1e-12)
            }
        }
    }

    func testUnixAddressLimitCountsUTF8AndTerminator() throws {
        let capacity = MemoryLayout.size(ofValue: sockaddr_un().sun_path)
        let path = String(repeating: "a", count: capacity - 3) + "é"
        try AutomationSocket.withAddress(path) { address, length in
            XCTAssertEqual(Int32(address.pointee.sa_family), AF_UNIX)
            XCTAssertEqual(Int(length), capacity + 2)
        }
        XCTAssertThrowsError(try AutomationSocket.withAddress(path + "a") { _, _ in XCTFail("Oversized address") })
    }

    private func temporaryRoot() throws -> URL {
        // macOS's per-user temporary directory plus a UUID can exceed sun_path.
        let root = URL(fileURLWithPath: "/tmp").appendingPathComponent("slab-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    @MainActor
    private func listener(_ path: String) -> AutomationSocketServer {
        AutomationSocketServer(path: path) { _, _ in
            XCTFail("No requests expected")
            throw AutomationError.unavailable
        }
    }

    @MainActor
    func testSocketPermissionsExclusiveOwnershipAndRestart() throws {
        let directory = try temporaryRoot().appendingPathComponent("Slab")
        let path = directory.appendingPathComponent("automation.sock").path
        let first = listener(path)
        let second = listener(path)
        defer { first.stop(); second.stop() }
        try first.start()
        try first.start()
        var info = stat()
        XCTAssertEqual(lstat(directory.path, &info), 0)
        XCTAssertEqual(info.st_mode & 0o777, 0o700)
        XCTAssertEqual(lstat(path, &info), 0)
        XCTAssertEqual(info.st_mode & S_IFMT, S_IFSOCK)
        XCTAssertEqual(info.st_mode & 0o777, 0o600)
        XCTAssertThrowsError(try second.start())
        first.stop()
        XCTAssertFalse(FileManager.default.fileExists(atPath: path))
        XCTAssertEqual(chmod(directory.path, 0o755), 0)
        try second.start()
        XCTAssertEqual(lstat(directory.path, &info), 0)
        XCTAssertEqual(info.st_mode & 0o777, 0o700)
    }

    @MainActor
    func testListenerPreservesOccupiedPathAndRefusesSymlinkDirectory() throws {
        let root = try temporaryRoot()
        let file = root.appendingPathComponent("automation.sock")
        let sentinel = Data("keep".utf8)
        try sentinel.write(to: file)
        let occupied = listener(file.path)
        defer { occupied.stop() }
        XCTAssertThrowsError(try occupied.start())
        XCTAssertEqual(try Data(contentsOf: file), sentinel)
        let link = root.appendingPathComponent("link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: root)
        let linked = listener(link.appendingPathComponent("other.sock").path)
        defer { linked.stop() }
        XCTAssertThrowsError(try linked.start())
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("other.sock").path))
    }
}
