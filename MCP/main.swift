import Foundation

let executable = Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])
let bundleURL = executable.resolvingSymlinksInPath()
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let version = Bundle(url: bundleURL)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
let server = MCPServer(version: version, send: AutomationSocketClient().send)

while let line = readLine() {
    if let response = server.reply(to: Data(line.utf8)) {
        do {
            try FileHandle.standardOutput.write(contentsOf: response + Data([10]))
        } catch {
            FileHandle.standardError.write(Data("slab-mcp: \(error.localizedDescription)\n".utf8))
            break
        }
    }
}
