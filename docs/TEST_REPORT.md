# Test report

- **Date:** 2026-12-15, with a connection check on 2026-12-16
- **Environment:** Windows 11 Pro, Node.js 26.3.1, Lightroom Classic 16.0.1
- **Method:** The built server was driven through the MCP SDK client and worked on a real catalog. Test photos were removed afterwards.

## Automated checks

Type check, lint and build pass, and so do all 50 tests. These use a simulated Lightroom ([TESTING.md](TESTING.md)).

## In Lightroom

| Area | Result |
|---|---|
| Search, metadata, keywords, collections, virtual copies | Pass |
| Develop sliders, tone curves, presets, snapshots | Pass |
| Subject, sky and background masks | Pass, 3 to 10 seconds each |
| Previews and all six export formats | Pass |
| File types: JPEG, DNG, NEF, CR2, CR3, ARW, RAF | Pass |
| Undo and redo | Pass, with one unexplained case below |

## Large batches

| Action | Photos | Time |
|---|---|---|
| Import, in the background | 200 | 260 s |
| Rating and title | 400 | 0.3 s |
| Keywords | 400 | 1.8 s |
| Develop edits | 400 | 1.6 to 2.5 s |
| Copy settings | 400 | 1.3 s |
| Export 1500 px, 16-bit TIFF | 400 | 12 s |
| Auto tone | 10 | 19 s |

## Open points

- Early on, one `undo` seemed to revert several steps. Every later try reverted exactly one, and the cause is unknown.
- The source was reorganized after these tests. Since then only the read-only tools that need no photos have been run again in Lightroom. The plugin code is the same.
- No export ran long enough to continue in the background. Exports use the same job code as imports.
- On macOS, CI covers the server, its tests and the installer. The plugin has not been tried in Lightroom there.
