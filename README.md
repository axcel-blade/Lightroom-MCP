# Lightroom MCP

[![CI](https://github.com/axcel-blade/Lightroom-MCP/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/axcel-blade/Lightroom-MCP/actions/workflows/ci.yml)
[![CD](https://github.com/axcel-blade/Lightroom-MCP/actions/workflows/cd.yml/badge.svg)](https://github.com/axcel-blade/Lightroom-MCP/actions/workflows/cd.yml)
[![Latest release](https://img.shields.io/github/v/release/axcel-blade/Lightroom-MCP?display_name=tag&logo=github)](https://github.com/axcel-blade/Lightroom-MCP/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-c4f82a)](LICENSE)
[![Node.js](https://img.shields.io/badge/node-20.12%2B-5FA04E?logo=nodedotjs&logoColor=white)](https://nodejs.org/)
[![pnpm](https://img.shields.io/badge/packaging-pnpm-F69220?logo=pnpm&logoColor=white)](https://pnpm.io/)
[![Lightroom Classic](https://img.shields.io/badge/Lightroom%20Classic-11%2B-31A8FF)](https://www.adobe.com/products/photoshop-lightroom-classic.html)
[![MCP](https://img.shields.io/badge/protocol-MCP-555)](docs/ARCHITECTURE.md)
[![Local only](https://img.shields.io/badge/bridge-local%20files-555)](docs/SECURITY.md)

An MCP server that lets AI assistants (Claude Desktop, Claude Code, Cursor, any MCP client) work in **Adobe Lightroom Classic**:
search the catalog, rate and keyword photos, edit them non-destructively, look at the result, and export.

It does not work with the cloud-based Lightroom app, which has no plugin support. This project is not affiliated with Adobe.

```
AI client ──stdio──> MCP server ──files in ~/.lightroom-mcp──> Lightroom plugin (Lua) ──> Lightroom Classic
```

> **What is tested:** tried by hand in Lightroom Classic 16.0.1 on Windows with JPEG, DNG, NEF, CR2, CR3, ARW and RAF files,
> in batches of up to 400 photos. On macOS the server and installer pass automated tests, but the plugin has not been tried in Lightroom.

## Install

You need Lightroom Classic 11 or later, Node.js 20.12+ and pnpm.

Windows (PowerShell):

```powershell
irm https://axcel-blade.github.io/Lightroom-MCP/install.ps1 | iex
```

macOS (Terminal):

```bash
curl -fsSL https://axcel-blade.github.io/Lightroom-MCP/install.sh | bash
```

The installer adds the Lightroom plugin and registers the server with the AI clients it finds.
Then restart Lightroom Classic and your AI client, and ask: *"Check the Lightroom status, then show me the selected photo."*

To install from source, or to see what the installer changes: [docs/INSTALLATION.md](docs/INSTALLATION.md).

## Tools

| Area | Tools |
|---|---|
| Find | `lightroom_status`, `get_selection`, `search_photos`, `get_photo`, `get_preview`, `select_photos` |
| Organize | `set_metadata`, `edit_keywords`, `list_keywords`, `list_collections`, `list_folders`, `create_collection`, `update_collection`, `delete_collection`, `create_virtual_copies`, `import_photos` |
| Develop | `get_develop_settings`, `set_develop_settings`, `copy_develop_settings`, `develop_action` (auto tone, auto white balance, reset), `add_ai_mask`, `list_presets`, `apply_preset`, `snapshot` |
| Output | `export_photos`, `job_status`, `undo` |

Tools that take `photos` use the current selection when it is omitted. If nothing is selected they stop, and never act on the whole catalog.
Every input is described in [docs/TOOLS.md](docs/TOOLS.md).

## Documentation

- **Start:** [Installation](docs/INSTALLATION.md), [Clients](docs/CLIENTS.md), [Configuration](docs/CONFIGURATION.md), [Examples](docs/EXAMPLES.md), [Troubleshooting](docs/TROUBLESHOOTING.md)
- **Reference:** [Tools](docs/TOOLS.md), [Supported features](docs/SUPPORTED_FEATURES.md), [Limitations](docs/LIMITATIONS.md)
- **Project:** [Architecture](docs/ARCHITECTURE.md), [Security](docs/SECURITY.md), [Development](docs/DEVELOPMENT.md), [Testing](docs/TESTING.md), [Test report](docs/TEST_REPORT.md)
- **Community:** [Contributing](CONTRIBUTING.md), [Support](SUPPORT.md), [Report a vulnerability](SECURITY.md)

## License

[MIT](LICENSE)
