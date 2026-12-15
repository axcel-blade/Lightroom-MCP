# Testing

`pnpm test` runs everything that does not need Lightroom:

| Folder | What it covers |
|---|---|
| `tests/unit/` | Bridge failures, search filters, the plugin installer, and that every plugin file is valid Lua 5.1 |
| `tests/integration/` | The whole path from MCP client to plugin, against a simulated Lightroom |
| `tests/security/` | The folder limits on import and export |

The integration tests run the plugin's real Lua source. `tests/helpers/fake-sdk.lua` stands in for Lightroom, and fails on any
SDK function it does not know and on catalog changes made outside a write block.

## In Lightroom

```powershell
pnpm build
pnpm test:e2e
```

This runs the read-only tools against the Lightroom Classic you have open. It changes nothing in the catalog.

The simulation cannot show how Lightroom itself behaves, so try plugin changes by hand too, on photos you can afford to lose.
Pay attention to AI masks, Auto Tone, large imports and raw files.
