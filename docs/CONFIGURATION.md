# Configuration

## Settings

Both are optional. Set them in your MCP client's `env` block, or in a `.env` file in the project folder (see `.env.example`).
The client's values win.

| Variable | Default | Purpose |
|---|---|---|
| `LIGHTROOM_MCP_ALLOWED_PATHS` | no limit | Folders that import and export may use, separated by `;` on Windows and `:` on macOS |
| `LIGHTROOM_MCP_TIMEOUT_MS` | `60000` | How long to wait for Lightroom to answer a call |

To add the server to a client, see [CLIENTS.md](CLIENTS.md).

## Installer options

| Windows | macOS | Environment variable | Effect |
|---|---|---|---|
| `-Version 1.0.0` | `--version 1.0.0` | `LIGHTROOM_MCP_VERSION` | Install that version |
| `-InstallDir D:\Tools` | `--dir ~/tools` | `LIGHTROOM_MCP_DIR` | Install folder |
| `-Archive file.zip` | `--archive file.zip` | | Install from a local release ZIP |
| `-NoClients` | `--no-clients` | `LIGHTROOM_MCP_CONFIGURE_CLIENTS=0` | Leave MCP client configs alone |
| `-Uninstall` | `--uninstall` | `LIGHTROOM_MCP_UNINSTALL=1` | Remove Lightroom MCP ([details](INSTALLATION.md#uninstall)) |
| `-NoPlugin` | `--no-plugin` | `LIGHTROOM_MCP_INSTALL_PLUGIN=0` | Do not install the Lightroom plugin |

The install folder's contents are replaced on every run, except `.env`. Use a folder of its own.
