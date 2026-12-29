# Changelog

## Unreleased

## 1.2.2 — 2026-12-29

- The website shows the steps after installing under both Windows and macOS.

## 1.2.1 — 2026-12-29

- The website has instructions to uninstall, for Windows and macOS.

## 1.2.0 — 2026-12-29

- The installers can remove Lightroom MCP again: `-Uninstall` on Windows, `--uninstall` on macOS.

## 1.1.0 — 2026-12-23

### Added

- The Windows installer installs Node.js, pnpm and Python if they are missing.
- The macOS installer installs Node.js and pnpm if they are missing. Node.js needs Homebrew.

### Fixed

- The Windows installer now works on a computer with the default PowerShell script policy, where installing pnpm was blocked.
- The Windows installer no longer stops with an error when `python` is only the Microsoft Store placeholder. It now installs Python.
- The installers install pnpm 10, the version the project uses, instead of the newest one.
- The Windows installer keeps the PATH entries of the current session after it installs a program.

## 1.0.0 — 2026-12-15

- MCP server for Lightroom Classic with 27 tools: search, metadata, keywords, collections, develop settings, AI masks, presets, snapshots, previews, import and export.
- Lightroom plugin that carries out the server's requests.
- Large imports and exports continue in the background.
- `install-plugin` command, installers for Windows and macOS, and an install site.
