import CoreFoundation
import Foundation

typealias JSONObject = [String: Any]

struct AutomationError: LocalizedError {
    let message: String
    var errorDescription: String? { message }

    init(_ message: String) {
        self.message = message
    }

    static let unavailable = AutomationError(
        "Slab isn't running, or AI assistant access is off. Turn it on in Slab → Settings → AI Assistants."
    )
}

enum AutomationJSON {
    static func decode(_ data: Data) throws -> Any {
        try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    static func encode(_ value: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .sortedKeys, .withoutEscapingSlashes])
    }

    static func text(_ value: Any) throws -> String {
        guard let text = String(data: try encode(value), encoding: .utf8) else {
            throw AutomationError("Could not encode the automation result as UTF-8.")
        }
        return text
    }

    static func integer(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        return number as? Int
    }

    static func isRequestID(_ value: Any) -> Bool {
        if value is String { return true }
        guard let number = value as? NSNumber else { return false }
        let value = number.doubleValue
        return CFGetTypeID(number) != CFBooleanGetTypeID() && value.isFinite && value.rounded(.towardZero) == value
    }
}

struct AutomationRequest {
    let id: Any
    let method: String
    let params: JSONObject

    init(id: Any, method: String, params: JSONObject = [:]) {
        self.id = id
        self.method = method
        self.params = params
    }

    init(json: JSONObject) throws {
        guard let id = json["id"], AutomationJSON.isRequestID(id),
              let method = json["method"] as? String, !method.isEmpty else {
            throw AutomationError("Expected a request with an id and method.")
        }
        guard let params = (json["params"] ?? JSONObject()) as? JSONObject else {
            throw AutomationError("Expected params to be an object.")
        }
        self.init(id: id, method: method, params: params)
    }

    var json: JSONObject { ["id": id, "method": method, "params": params] }
}

struct AutomationResponse {
    let id: Any
    let outcome: Result<Any, AutomationError>

    init(id: Any, outcome: Result<Any, AutomationError>) {
        self.id = id
        self.outcome = outcome
    }

    init(json: JSONObject) throws {
        guard let id = json["id"], AutomationJSON.isRequestID(id) else {
            throw AutomationError("Invalid response from Slab.")
        }
        if let result = json["result"], json["error"] == nil {
            self.init(id: id, outcome: .success(result))
        } else if json["result"] == nil, let error = json["error"] as? JSONObject, let message = error["message"] as? String {
            self.init(id: id, outcome: .failure(AutomationError(message)))
        } else {
            throw AutomationError("Invalid response from Slab.")
        }
    }

    var json: JSONObject {
        switch outcome {
        case .success(let result): return ["id": id, "result": result]
        case .failure(let error): return ["id": id, "error": ["message": error.message]]
        }
    }
}
