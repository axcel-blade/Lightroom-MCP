# Installation

## Requirements

| Component | Version |
|---|---|
| Lightroom Classic | 11 or later (tested with 16.0.1) |
| Windows or macOS | Any version your Lightroom Classic supports. The plugin is untested on macOS. |
| Node.js | 20.12 or later |
| pnpm | 10, through `corepack enable` |

## One-line installer

Read a script before you run it.

Windows (PowerShell):

```powershell
irm https://axcel-blade.github.io/Lightroom-MCP/install.ps1 | iex
```

macOS (Terminal):

```bash
curl -fsSL https://axcel-blade.github.io/Lightroom-MCP/install.sh | bash
```

The installer downloads the latest release, checks its SHA-256, and installs it to `%LOCALAPPDATA%\LightroomMCP` or
`~/Library/Application Support/LightroomMCP`. It then installs the plugin and adds the server to the
[MCP clients it finds](CLIENTS.md).

On Windows, the installer also installs Node.js, pnpm and Python if they are missing, with winget and npm. On macOS, it installs Node.js with Homebrew, and pnpm.

## From source

```powershell
git clone https://github.com/axcel-blade/Lightroom-MCP.git
cd Lightroom-MCP
powershell -ExecutionPolicy Bypass -File scripts\install.ps1
```

On macOS, run `./scripts/install.sh` instead. The script installs dependencies, builds the server, installs the plugin and prints the
config to add to your [MCP client](CLIENTS.md).

## The Lightroom plugin

`pnpm install-plugin` copies the plugin into Lightroom's `Modules` folder. Restart Lightroom Classic to load it.

To add it yourself instead, use **File > Plug-in Manager > Add** and pick `lightroom-scripts/LightroomMCP.lrplugin`.
Use one way or the other, not both.

The plugin starts with Lightroom. To stop or start it, use **File > Plug-in Extras**.

## Check it

Restart your MCP client and ask: *"Check the Lightroom status."* It should name your Lightroom version and catalog.
If not, run `scripts\diagnostics.ps1` (macOS: `./scripts/diagnostics.sh`) and see [TROUBLESHOOTING.md](TROUBLESHOOTING.md).
