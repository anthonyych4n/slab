import SwiftUI

@MainActor
struct AssistantsPane: View {
    #if !APP_STORE
    @AppStorage(Defaults.automationEnabledKey) private var enabled = false
    @ObservedObject private var automation = AutomationController.shared
    @State private var copied: String?

    private var helperPath: String {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/slab-mcp").path
    }

    var body: some View {
        FormPage(title: "AI Assistants", subtitle: "Let local AI tools arrange your windows.") {
            Section {
                Toggle(isOn: $enabled) {
                    SettingLabel("Allow AI assistant access",
                                 detail: "Tools on this Mac running under your account can read window titles, move windows, and open apps and links.")
                }
                LabeledContent("Status") {
                    Text(statusText)
                        .foregroundStyle(statusColor)
                }
            }
            Section("Setup") {
                LabeledContent("Helper path") {
                    Text(helperPath)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                }
                copyRow("Claude Code", detail: "Run in the project where you use Claude Code.", snippet: claudeCommand)
                copyRow("Codex CLI", detail: "Add to ~/.codex/config.toml.", snippet: codexConfig)
                copyRow("Claude Desktop / Cursor", detail: "Add the slab entry under mcpServers in your MCP config.",
                        snippet: desktopConfig)
            }
        }
    }

    private var statusText: String {
        guard enabled else { return "Off" }
        switch automation.status {
        case .off: return "Waiting for Accessibility access"
        case .listening: return "Listening"
        case .error(let message): return "Error · \(message)"
        }
    }

    private var statusColor: Color {
        if enabled, case .error = automation.status { return .orange }
        return .secondary
    }

    private var claudeCommand: String {
        // POSIX single quotes keep spaces and shell metacharacters literal.
        let escapedPath = helperPath.replacingOccurrences(of: "'", with: "'\\''")
        return "claude mcp add slab -- '\(escapedPath)'"
    }

    private var codexConfig: String {
        let path = helperPath.unicodeScalars.map { scalar in
            // TOML basic strings require DEL to be escaped too.
            if scalar.value == 127 { return "\\u007F" }
            switch scalar {
            case "\"": return "\\\""
            case "\\": return "\\\\"
            case _ where scalar.value < 32: return String(format: "\\u%04X", scalar.value)
            default: return String(scalar)
            }
        }.joined()
        return "[mcp_servers.slab]\ncommand = \"\(path)\""
    }

    private var desktopConfig: String {
        (try? AutomationJSON.text(["mcpServers": ["slab": ["command": helperPath]]])) ?? ""
    }

    private func copyRow(_ name: String, detail: String, snippet: String) -> some View {
        HStack {
            SettingLabel(name, detail: detail)
            Spacer()
            Button(copied == name ? "Copied" : "Copy") {
                NSPasteboard.general.clearContents()
                if NSPasteboard.general.setString(snippet, forType: .string) { copied = name }
            }
            .accessibilityLabel("Copy \(name) setup")
        }
    }
    #else
    var body: some View {
        FormPage(title: "AI Assistants", subtitle: "Arrange windows with AI tools.") {
            Section {
                Text("AI assistant access is available in the direct-download version of Slab.")
            }
        }
    }
    #endif
}
