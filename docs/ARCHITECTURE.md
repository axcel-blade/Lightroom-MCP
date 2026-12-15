# Architecture

```
AI client ──stdio──> MCP server (Node.js) ──files in ~/.lightroom-mcp/bridge──> plugin (Lua) ──> Lightroom Classic
```

Lightroom Classic can be controlled only from a plugin, and plugins cannot run a server of their own. So the two sides
exchange files.

## A call, step by step

1. The server checks the input against the tool's schema and writes `requests/<id>.json`.
2. The plugin looks for requests in a loop. It claims one by deleting the file, then runs the command.
3. It writes `responses/<id>.json`, which the server reads and deletes.

Both sides write to a temporary file and rename it, so neither reads a half-written one. The plugin also writes `status.json`
every 2 seconds. The server uses it to tell whether the plugin is running and speaks the same protocol version.

If a call times out, the server deletes the request. If that works, Lightroom never started it, and the error is `TIMEOUT`.
If the file is already gone, the plugin has it, and the error is `OUTCOME_UNKNOWN`.

Long imports and exports run as background tasks. After 25 seconds the tool returns a job id for `job_status`.

Security is covered in [SECURITY.md](SECURITY.md).

## Code

| Path | Contents |
|---|---|
| `src/index.ts`, `src/server.ts` | Command line entry and MCP server |
| `src/config/` | Settings |
| `src/lightroom/` | File bridge and plugin installer |
| `src/mcp/tools/` | Tools, one file per area |
| `src/schemas/` | Search filters and develop sliders, and how they map to Lightroom's names |
| `src/utils/` | Path checks |
| `lightroom-scripts/LightroomMCP.lrplugin/` | The plugin: `Bridge.lua` runs the loop, `Library.lua`, `Develop.lua` and `Output.lua` hold the commands, and `Jobs.lua` runs background work |
