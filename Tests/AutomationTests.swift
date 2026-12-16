import CoreGraphics
import Foundation
import XCTest
@testable import Slab

final class AutomationTests: XCTestCase {
    func testSocketRequestAndResponseRoundTrip() throws {
        let request = AutomationRequest(id: "call-9", method: "snap_window", params: ["window_id": 12, "position": "left_half"])
        let decoded = try AutomationRequest(json: object(AutomationJSON.encode(request.json)))
        XCTAssertEqual(decoded.id as? String, "call-9")
        XCTAssertEqual(decoded.method, "snap_window")
        XCTAssertEqual(decoded.params["window_id"] as? Int, 12)
        XCTAssertEqual(decoded.params["position"] as? String, "left_half")

        let response = AutomationResponse(id: 1, outcome: .success([["window_id": 12]]))
        let result = try AutomationResponse(json: object(AutomationJSON.encode(response.json)))
        let windows = try result.outcome.get() as? [JSONObject]
        XCTAssertEqual(result.id as? Int, 1)
        XCTAssertEqual(windows?.first?["window_id"] as? Int, 12)

        let failure = AutomationResponse(id: 2, outcome: .failure(AutomationError("Window closed.")))
        let error = try AutomationResponse(json: object(AutomationJSON.encode(failure.json)))
        XCTAssertThrowsError(try error.outcome.get()) { XCTAssertEqual($0.localizedDescription, "Window closed.") }
        XCTAssertThrowsError(try AutomationRequest(json: ["id": true, "method": "list_windows"]))
        XCTAssertThrowsError(try AutomationRequest(json: ["id": 1, "method": "list_windows", "params": []]))
        XCTAssertThrowsError(try AutomationResponse(json: ["id": 1, "result": [], "error": ["message": "Contradiction"]]))
    }

    func testSnapArguments() throws {
        let params: JSONObject = ["app": "com.apple.Terminal", "title_contains": "Tests", "position": "left_half", "display": "next"]
        let command = try AutomationCommand(tool: .snapWindow, params: params)
        guard case .snapWindow(.app(let app, let title), .position(.leftHalf), .next?) = command else {
            return XCTFail("Expected a named app, left-half position and next display")
        }
        XCTAssertEqual(app, "com.apple.Terminal")
        XCTAssertEqual(title, "Tests")

        let invalid: [JSONObject] = [
            ["app": "Terminal", "window_id": 1, "position": "left_half"],
            ["window_id": 1, "title_contains": "Tests", "position": "left_half"],
            ["window_id": true, "position": "left_half"],
            ["window_id": -1, "position": "left_half"],
            ["window_id": 1.25, "position": "left_half"],
            ["window_id": 1, "display": "next"],
            ["window_id": 1, "layout": "quad"],
            ["window_id": 1, "layout": "quad", "zone": "topLeft", "position": "left_half"],
            ["window_id": 1, "position": "left"],
            ["window_id": 1, "position": "left_half", "display": true],
            ["window_id": 1, "position": "left_half", "display": "primary"],
            ["window_id": 1, "position": "left_half", "screen": 1]
        ]
        for params in invalid {
            XCTAssertThrowsError(try AutomationCommand(tool: .snapWindow, params: params))
        }
    }

    func testOpeningAndLayoutArguments() throws {
        for url in ["http://localhost:3000", "https://example.com/page"] {
            guard case .openURL(let parsed, nil, nil) = try AutomationCommand(tool: .openURL, params: ["url": url]) else {
                return XCTFail("Expected an HTTP(S) URL")
            }
            XCTAssertEqual(parsed.absoluteString, url)
        }
        for url in ["file:///tmp/slab", "javascript:example()", "https:/page", "//example.com", "localhost:3000"] {
            XCTAssertThrowsError(try AutomationCommand(tool: .openURL, params: ["url": url]))
        }
        XCTAssertThrowsError(try AutomationCommand(tool: .openApp, params: ["app": "Terminal", "display": 10]))

        let assignment: JSONObject = ["zone": "left", "window_id": 12]
        let command = try AutomationCommand(tool: .applyLayout, params: ["layout": "leftRight", "assignments": [assignment]])
        guard case .applyLayout(let layout, let assignments, nil) = command else {
            return XCTFail("Expected layout assignments")
        }
        XCTAssertEqual(layout, "leftRight")
        XCTAssertEqual(assignments.map(\.zone), ["left"])
        XCTAssertThrowsError(try AutomationCommand(tool: .applyLayout, params: ["layout": "leftRight", "assignments": []]))
        XCTAssertThrowsError(try AutomationCommand(tool: .applyLayout, params: ["layout": "leftRight", "assignments": [assignment, assignment]]))
    }

    func testPositionUnitRects() {
        XCTAssertEqual(AutomationPosition(rawValue: "left_half")?.unitRect(portrait: false), CGRect(x: 0, y: 0, width: 0.5, height: 1))
        XCTAssertEqual(AutomationPosition(rawValue: "top_right")?.unitRect(portrait: false), CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5))
        XCTAssertEqual(AutomationPosition.maximize.unitRect(portrait: true), CGRect(x: 0, y: 0, width: 1, height: 1))
        XCTAssertEqual(AutomationPosition.lastTwoThirds.unitRect(portrait: false), CGRect(x: 1.0 / 3, y: 0, width: 2.0 / 3, height: 1))
        XCTAssertEqual(AutomationPosition.firstThird.unitRect(portrait: true), CGRect(x: 0, y: 1 - 1.0 / 3, width: 1, height: 1.0 / 3))
        XCTAssertEqual(AutomationPosition(rawValue: "almost_maximize")?.unitRect(portrait: false), HotkeyAction.almostMaximizeUnitRect)
        XCTAssertNil(AutomationPosition.center.unitRect(portrait: false))
        XCTAssertEqual(AutomationPosition.allCases.count, 16)
    }

    func testMCPHandshakeToolsAndErrors() throws {
        var forwarded: [AutomationRequest] = []
        let server = MCPServer(version: "1.2") { request in
            forwarded.append(request)
            return AutomationResponse(id: request.id, outcome: .success([["window_id": 9]]))
        }

        for (requested, expected) in [("2025-06-18", "2025-06-18"), ("2025-03-26", "2025-03-26"), ("older", "2025-06-18")] {
            let reply = try response(from: server, method: "initialize", params: ["protocolVersion": requested])
            XCTAssertEqual(reply["jsonrpc"] as? String, "2.0")
            XCTAssertEqual(reply["id"] as? Int, 1)
            let result = try XCTUnwrap(reply["result"] as? JSONObject)
            XCTAssertEqual(result["protocolVersion"] as? String, expected)
            XCTAssertEqual(result["serverInfo"] as? [String: String], ["name": "slab", "version": "1.2"])
            XCTAssertNotNil((result["capabilities"] as? JSONObject)?["tools"] as? JSONObject)
        }

        let notification = try AutomationJSON.encode(["jsonrpc": "2.0", "method": "notifications/initialized"])
        XCTAssertNil(server.reply(to: notification))
        let ping = try response(from: server, method: "ping")
        XCTAssertNotNil(ping["result"] as? JSONObject)

        let listing = try response(from: server, method: "tools/list")
        let tools = try XCTUnwrap((listing["result"] as? JSONObject)?["tools"] as? [JSONObject])
        XCTAssertEqual(Set(tools.compactMap { $0["name"] as? String }), Set(AutomationTool.allCases.map(\.rawValue)))
        XCTAssertTrue(tools.allSatisfy { ($0["inputSchema"] as? JSONObject)?["type"] as? String == "object" })
        XCTAssertTrue(forwarded.isEmpty)

        let call = try response(from: server, method: "tools/call", params: ["name": "list_windows"], id: "sample")
        let result = try XCTUnwrap(call["result"] as? JSONObject)
        let content = try XCTUnwrap((result["content"] as? [JSONObject])?.first)
        XCTAssertEqual(call["id"] as? String, "sample")
        XCTAssertEqual(result["isError"] as? Bool, false)
        XCTAssertEqual(content["type"] as? String, "text")
        XCTAssertEqual(content["text"] as? String, #"[{"window_id":9}]"#)
        XCTAssertEqual(forwarded.first?.method, "list_windows")

        let unknown = try response(from: server, method: "unknown")
        XCTAssertEqual((unknown["error"] as? JSONObject)?["code"] as? Int, -32601)
        let unknownTool = try response(from: server, method: "tools/call", params: ["name": "unknown"])
        XCTAssertEqual((unknownTool["error"] as? JSONObject)?["code"] as? Int, -32602)
        let invalid = try response(from: server, method: "tools/call", params: ["name": "open_url"])
        XCTAssertEqual((invalid["result"] as? JSONObject)?["isError"] as? Bool, true)
        XCTAssertEqual(forwarded.count, 1)
    }

    func testMCPTransportFailureAndLegacyBatch() throws {
        let server = MCPServer(version: "1.0") { _ in throw AutomationError.unavailable }
        let reply = try response(from: server, method: "tools/call", params: ["name": "list_windows"])
        let result = try XCTUnwrap(reply["result"] as? JSONObject)
        XCTAssertEqual(result["isError"] as? Bool, true)
        XCTAssertEqual((result["content"] as? [JSONObject])?.first?["text"] as? String, AutomationError.unavailable.message)

        _ = try response(from: server, method: "initialize", params: ["protocolVersion": "2025-03-26"])
        let batch = Data(#"[{"jsonrpc":"2.0","method":"notifications/initialized"},{"jsonrpc":"2.0","id":2,"method":"ping"}]"#.utf8)
        let encoded = try XCTUnwrap(server.reply(to: batch))
        let replies = try XCTUnwrap(AutomationJSON.decode(encoded) as? [JSONObject])
        XCTAssertEqual(replies.count, 1)
        XCTAssertEqual(replies.first?["id"] as? Int, 2)
    }

    private func object(_ data: Data) throws -> JSONObject {
        try XCTUnwrap(AutomationJSON.decode(data) as? JSONObject)
    }

    private func response(from server: MCPServer, method: String, params: JSONObject = [:], id: Any = 1) throws -> JSONObject {
        let request = try AutomationJSON.encode(["jsonrpc": "2.0", "id": id, "method": method, "params": params])
        return try object(XCTUnwrap(server.reply(to: request)))
    }
}
