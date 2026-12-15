# Development

```powershell
pnpm install
```

| Command | Purpose |
|---|---|
| `pnpm dev` | Run the server from source, with reload |
| `pnpm build` | Compile `src/` to `dist/` |
| `pnpm typecheck`, `pnpm lint` | Static checks |
| `pnpm test` | All tests that do not need Lightroom |
| `pnpm test:e2e` | Read-only checks against the running Lightroom ([TESTING.md](TESTING.md)) |
| `pnpm docs:tools` | Regenerate [TOOLS.md](TOOLS.md). CI fails if it is out of date. |
| `pnpm install-plugin` | Copy the plugin into Lightroom's `Modules` folder |
| `pnpm pack:release` | Build the release ZIP in `release/`. Run `pnpm build` first. |
| `pnpm smoke` | Check that the built server starts |
| `pnpm --dir site install`, then `pnpm --dir site dev` | Run the install site |

The folders are described in [ARCHITECTURE.md](ARCHITECTURE.md#code).

## Working on the plugin

Add `lightroom-scripts/LightroomMCP.lrplugin` in **File > Plug-in Manager**, and choose **Reload Plug-in** after each change.
Lightroom runs Lua 5.1.

## Adding a tool

1. Add a function to `Library`, `Develop` or `Output` in the plugin. Its name becomes the command.
   Change the catalog only inside `Common.write`, and raise errors with `Common.fail`.
2. Add the tool to the matching file in `src/mcp/tools/`. Check paths with `checkPath`.
3. Teach `tests/helpers/fake-sdk.lua` any SDK call it does not know, and add a test to `tests/integration/`.
4. Run `pnpm docs:tools`, add the tool to the README table, and update `CHANGELOG.md`.

If you change the request or response format, raise the protocol number in both `src/lightroom/bridge.ts` and `Bridge.lua`.
