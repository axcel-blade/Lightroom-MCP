#!/usr/bin/env bash
# Checks the runtime, Lightroom Classic, the plugin and the connection.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "Node.js: $(node -v 2>/dev/null || echo 'not found')"
echo "pnpm: $(pnpm -v 2>/dev/null || echo 'not found (run: corepack enable)')"
if [[ -f "$ROOT/dist/index.js" ]]; then echo "Server: built"; else echo "Server: not built (run: pnpm build)"; fi

APP="/Applications/Adobe Lightroom Classic/Adobe Lightroom Classic.app"
if [[ -d "$APP" ]]; then echo "Lightroom Classic: installed"; else echo "Lightroom Classic: not found at $APP"; fi
if pgrep -f "Adobe Lightroom Classic.app" >/dev/null; then echo "Lightroom Classic: running"; else echo "Lightroom Classic: not running"; fi

PLUGIN="$HOME/Library/Application Support/Adobe/Lightroom/Modules/LightroomMCP.lrplugin"
if [[ -d "$PLUGIN" ]]; then echo "Plugin: installed"; else echo "Plugin: not in the Modules folder (fine if you added it yourself in File > Plug-in Manager)"; fi

STATUS="$HOME/.lightroom-mcp/bridge/status.json"
if [[ ! -f "$STATUS" ]]; then
  echo "Connection: the plugin is not running. Restart Lightroom Classic."
elif node -e 'const s = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")); process.exit(Date.now() / 1000 - s.time < 15 ? 0 : 1)' "$STATUS"; then
  echo "Connection: ok"
else
  echo "Connection: no recent sign of the plugin. Close any dialog in Lightroom, then choose File > Plug-in Extras > Start MCP bridge."
fi
