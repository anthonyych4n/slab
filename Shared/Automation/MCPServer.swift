import Foundation

final class MCPServer {
    private let version: String
    private let send: (AutomationRequest) throws -> AutomationResponse
    private var negotiatedVersion: String?

    init(version: String, send: @escaping (AutomationRequest) throws -> AutomationResponse) {
        self.version = version
        self.send = send
    }

    private static let versions = ["2025-06-18", "2025-03-26"]

    func reply(to line: Data) -> Data? {
        let message: Any
        do {
            message = try AutomationJSON.decode(line)
        } catch {
            return try? AutomationJSON.encode(failure(-32700, "Parse error", id: NSNull()))
        }
        if negotiatedVersion == "2025-03-26", let batch = message as? [Any], !batch.isEmpty {
            let replies = batch.compactMap(respond(to:))
            return replies.isEmpty ? nil : try? AutomationJSON.encode(replies)
        }
        guard let reply = respond(to: message) else { return nil }
        return try? AutomationJSON.encode(reply)
    }

    private func respond(to message: Any) -> JSONObject? {
        guard let request = message as? JSONObject, request["jsonrpc"] as? String == "2.0",
              let method = request["method"] as? String else {
            return failure(-32600, "Invalid request", id: NSNull())
        }
        // Notifications (including notifications/initialized) never receive a reply.
        guard let id = request["id"] else { return nil }
        guard AutomationJSON.isRequestID(id) else {
            return failure(-32600, "Invalid request ID", id: NSNull())
        }
        guard let params = (request["params"] ?? JSONObject()) as? JSONObject else {
            return failure(-32602, "Expected params to be an object", id: id)
        }
        return respond(to: method, params: params, id: id)
    }

    private func respond(to method: String, params: JSONObject, id: Any) -> JSONObject {
        switch method {
        case "initialize":
            guard let requested = params["protocolVersion"] as? String else {
                return failure(-32602, "Expected a protocolVersion string", id: id)
            }
            let version = Self.versions.contains(requested) ? requested : Self.versions[0]
            negotiatedVersion = version
            return success([
                "protocolVersion": version,
                "serverInfo": ["name": "slab", "version": self.version],
                "capabilities": ["tools": JSONObject()]
            ], id: id)
        case "ping":
            return success([:], id: id)
        case "tools/list":
            return success(["tools": AutomationTool.allCases.map(\.definition)], id: id)
        case "tools/call":
            return call(params, id: id)
        default:
            return failure(-32601, "Method not found", id: id)
        }
    }

    private func call(_ params: JSONObject, id: Any) -> JSONObject {
        guard let name = params["name"] as? String, let tool = AutomationTool(rawValue: name) else {
            return failure(-32602, "Unknown or missing tool name", id: id)
        }
        guard let args = (params["arguments"] ?? JSONObject()) as? JSONObject else {
            return failure(-32602, "Expected tool arguments to be an object", id: id)
        }
        do {
            _ = try AutomationCommand(tool: tool, params: args)
            let result = try send(AutomationRequest(id: id, method: name, params: args)).outcome.get()
            return toolResult(try AutomationJSON.text(result), isError: false, id: id)
        } catch {
            return toolResult(error.localizedDescription, isError: true, id: id)
        }
    }

    private func toolResult(_ text: String, isError: Bool, id: Any) -> JSONObject {
        success(["content": [["type": "text", "text": text]], "isError": isError], id: id)
    }

    private func success(_ result: JSONObject, id: Any) -> JSONObject {
        ["jsonrpc": "2.0", "id": id, "result": result]
    }

    private func failure(_ code: Int, _ message: String, id: Any) -> JSONObject {
        ["jsonrpc": "2.0", "id": id, "error": ["code": code, "message": message]]
    }
}
