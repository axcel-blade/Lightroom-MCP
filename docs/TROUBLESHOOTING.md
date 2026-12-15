# Troubleshooting

Start with `scripts\diagnostics.ps1` (macOS: `./scripts/diagnostics.sh`). It checks the plugin and the connection.

| Error | Meaning | What to do |
|---|---|---|
| `NOT_CONNECTED` | Lightroom is closed, a dialog is open in it, or the plugin is not running | Close any dialog. Check that the plugin is enabled in **File > Plug-in Manager**, then choose **File > Plug-in Extras > Start MCP bridge**. |
| `VERSION_MISMATCH` | The plugin and server are from different versions | Run `pnpm install-plugin` and restart Lightroom. |
| `TIMEOUT` | Lightroom was busy and never started the call. Nothing was changed. | Try again when Lightroom is idle. |
| `OUTCOME_UNKNOWN` | The call started but did not finish in time | Look for an open dialog. Check the photos before trying again, because the change may still complete. |
| `CATALOG_BUSY` | Another change was holding the catalog. Nothing was changed. | Try again. |
| `NO_PHOTOS` | No photos were given and none are selected | Select photos in Lightroom, or pass ids. |
| `MASK_NOT_READY` | Lightroom did not finish detecting the area in time | Try again with a larger `waitSeconds`. |

**An edit does not show in a thumbnail.** Thumbnails can lag behind edits. Use `get_preview` with mode `render`.

**"No subject detected" appears in Lightroom.** Click **OK**. Every tool waits until you do.

**The plugin is listed twice in Plug-in Manager.** It was both installed and added by hand. Remove the one you added.
