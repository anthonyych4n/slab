#!/usr/bin/env python3
"""Check a signed direct-download Slab bundle without opening any windows."""
import json
import plistlib
import subprocess
import sys
from pathlib import Path


def require(condition, message):
    if not condition:
        raise SystemExit(message)


app = Path(sys.argv[1]).resolve()
subprocess.run(["codesign", "--verify", "--strict", "--deep", app], check=True)
contents = app / "Contents"
info = plistlib.loads((contents / "Info.plist").read_bytes())
require(info["LSUIElement"] is True, "Expected a menu bar app")
require((contents / "MacOS" / info["CFBundleExecutable"]).is_file(), "Missing executable")
resources = contents / "Resources"
require((resources / "AppIcon.icns").is_file(), "Missing app icon")
plistlib.loads((resources / "PrivacyInfo.xcprivacy").read_bytes())

messages = [
    {"id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18"}},
    {"method": "notifications/initialized"},
    {"id": 2, "method": "tools/list"},
    {"id": 3, "method": "ping"},
]
request = "".join(json.dumps({"jsonrpc": "2.0", **m}) + "\n" for m in messages)
result = subprocess.run(
    [contents / "Helpers" / "slab-mcp"], input=request, text=True,
    stdout=subprocess.PIPE, check=True, timeout=10,
)
responses = [json.loads(line) for line in result.stdout.splitlines()]
require([r["id"] for r in responses] == [1, 2, 3], "Unexpected MCP reply IDs")
hello, tools, pong = [r["result"] for r in responses]
require(hello["serverInfo"]["version"] == info["CFBundleShortVersionString"], "MCP version mismatch")
require(hello["protocolVersion"] == "2025-06-18" and pong == {}, "MCP handshake failed")
names = sorted(t["name"] for t in tools["tools"])
require(names == sorted([
    "list_windows", "list_displays", "list_layouts", "open_app", "open_url",
    "focus_window", "snap_window", "apply_layout",
]), "Unexpected MCP tools")
print(f"Verified Slab {info['CFBundleShortVersionString']}, signature, resources and {len(names)} MCP tools.")
