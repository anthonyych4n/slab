# Slab MCP

Slab can give a local AI assistant tools to find, focus, open, and arrange Mac windows. Try asking it to “open http://localhost:3000 on the right two-thirds of my display and snap Terminal to the left third.”

## Enable access

1. Run the direct-download version of Slab and grant Slab Accessibility access in macOS System Settings.
2. Open **Slab → Settings → AI Assistants**. Enable **Allow AI assistant access** and check that the status reads **Listening**.
3. Copy the setup snippet for your assistant from the same pane. Each snippet uses the helper path for your installation. Keep Slab running while you use its tools.

Access is off by default. When enabled, software running under your macOS account can read visible window titles and app names, move or focus windows, and open apps or web links. Slab and the `slab-mcp` helper communicate through a private Unix socket on this Mac. Slab sends the results to your assistant locally. Your assistant's own privacy settings govern what it does with that data. Turn the toggle off to close the socket and stop accepting tool calls.

## Connect an assistant

These examples assume you installed Slab in `/Applications`. The path shown in Slab's AI Assistants pane takes precedence if you installed it elsewhere.

### Claude Code

Run this in the project where you use Claude Code, then use `/mcp` in Claude Code to check that Slab appears. [Claude Code MCP setup](https://code.claude.com/docs/en/mcp#option-3-add-a-local-stdio-server)

```sh
claude mcp add slab -- "/Applications/Slab.app/Contents/Helpers/slab-mcp"
```

### Codex CLI

Add the following table to `~/.codex/config.toml`, then start a new Codex session. [Codex MCP setup](https://learn.chatgpt.com/docs/extend/mcp?surface=cli)

```toml
[mcp_servers.slab]
command = "/Applications/Slab.app/Contents/Helpers/slab-mcp"
```

### Claude Desktop and Cursor

For Claude Desktop, edit `~/Library/Application Support/Claude/claude_desktop_config.json` and quit and reopen the app. For Cursor, edit `.cursor/mcp.json` in your project or `~/.cursor/mcp.json` for all projects. Add the `slab` entry alongside any existing servers under `mcpServers`. [Local MCP client setup](https://py.sdk.modelcontextprotocol.io/get-started/real-host/)

```json
{
  "mcpServers": {
    "slab": {
      "command": "/Applications/Slab.app/Contents/Helpers/slab-mcp"
    }
  }
}
```

## Tool reference

| Tool | Arguments and result |
| --- | --- |
| `list_windows` | Lists visible windows front to back with window IDs, apps, bundle IDs, titles, frames, and display IDs. |
| `list_displays` | Lists display IDs, names, full frames, usable frames, and the main display. |
| `list_layouts` | Lists built-in and custom layouts with zone IDs and labels. |
| `snap_window` | Takes a window selector and a placement, with an optional `display`. Returns the window ID and its final frame. |
| `apply_layout` | Takes a `layout` and `assignments`, with an optional `display`. Each assignment specifies a `zone` and either `window_id` or `app`. All zones go on one display, which defaults to the first assigned window's display. Returns the placement result or move error for each assignment. |
| `focus_window` | Takes a window selector and brings the matched window forward. |
| `open_url` | Takes an absolute HTTP or HTTPS `url` and opens it in the default browser. With a placement, Slab waits briefly for a browser window and returns its final frame. |
| `open_app` | Takes an `app` name or bundle ID and launches or activates it. With a placement, Slab waits briefly for a window and returns its final frame. |

**Window selectors** use either a numeric `window_id` from `list_windows` or an `app` name or bundle ID. Add `title_contains` to narrow an app match for `snap_window` or `focus_window`. Matches are case-insensitive. The frontmost matching visible window wins.

**Placement** uses a `position` or a `layout` and `zone` from `list_layouts`. An optional `display` uses an ID from `list_displays`, or `next` or `previous` relative to the window's current display. Frames use macOS Quartz desktop coordinates in points, with a top-left origin on the main display.

| Positions | Supported values |
| --- | --- |
| Halves | `left_half`, `right_half`, `top_half`, `bottom_half` |
| Corners | `top_left`, `top_right`, `bottom_left`, `bottom_right` |
| Thirds | `first_third`, `center_third`, `last_third`, `first_two_thirds`, `last_two_thirds` |
| Sizing | `maximize`, `center`, `almost_maximize` |

Thirds run left to right on landscape displays and top to bottom on portrait displays. Slab applies its window-gap setting to tiles and layout zones. `center` preserves the window's size where it fits, and `almost_maximize` uses the same centered 90% size as the hotkey.

## Troubleshooting

- **“Slab isn't running, or AI assistant access is off.”** Start Slab, enable access in **Settings → AI Assistants**, and check that the status says **Listening**. Grant Accessibility access if Slab is still waiting for it.
- **The pane offers the direct download.** Install the direct-download build to use Slab MCP. The Mac App Store build excludes the helper.
- **The assistant can't start the helper.** Copy the path from Slab again if you moved the app. If you use a local development build, check that `Contents/Helpers/slab-mcp` exists and is executable.
- **A window is missing or moved to a different size.** Bring its app and window into view, then call `list_windows` again. Some windows have empty titles or enforce a minimum size. If an app takes longer to open, use `snap_window` once its window appears.
