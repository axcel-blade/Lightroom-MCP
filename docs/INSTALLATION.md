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

## Uninstall

Quit your AI clients first. The installer also removes what it installed.

Windows (PowerShell):

```powershell
& ([scriptblock]::Create((irm https://axcel-blade.github.io/Lightroom-MCP/install.ps1))) -Uninstall
```

macOS (Terminal):

```bash
curl -fsSL https://axcel-blade.github.io/Lightroom-MCP/install.sh | bash -s -- --uninstall
```

This removes the install folder, its `lightroom` entries in your MCP clients, and its plugin in Lightroom. Client entries that start another copy of the server
stay, and so do your documents, files in the install folder's `output`, Node.js and pnpm. For a custom folder, add
`-InstallDir` (macOS: `--dir`).

If you installed from source, remove the `lightroom` entry from your clients and what the server put in Lightroom, then delete the project folder.
