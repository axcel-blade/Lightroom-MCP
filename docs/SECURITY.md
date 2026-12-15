# Security

Tool inputs come from an AI model, which may have read untrusted content. The server therefore limits what any call can do.

- The plugin runs a fixed list of commands (`Handlers.lua`). No tool runs code from the client.
- There is no network port. Any program running under your user account could write a request file, as it could already change your photos directly.
- `LIGHTROOM_MCP_ALLOWED_PATHS` limits the folders that import and export may use.
- Edits are non-destructive, and catalog changes appear in Lightroom's Undo and History.
- Exports never overwrite a file unless the call says so.
- With no photos given and none selected, tools stop. They never act on the whole catalog.

## Recommendations

- Set `LIGHTROOM_MCP_ALLOWED_PATHS` to the folders you import from and export to. Without it, those tools can use any folder you can.
- Let your AI client ask before it runs a tool that makes changes.
- Back up your catalog, as you would before any large batch of edits.

To report a vulnerability, follow the [security policy](../SECURITY.md).
