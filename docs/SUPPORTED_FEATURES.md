# Supported features

"Live" means checked by hand in Lightroom Classic 16.0.1 on Windows ([TEST_REPORT.md](TEST_REPORT.md)).
Every input is listed in [TOOLS.md](TOOLS.md).

| Feature | Tools | Status |
|---|---|---|
| Connection, selection and search | `lightroom_status`, `get_selection`, `search_photos`, `get_photo`, `select_photos` | Live |
| See a photo, with edits applied | `get_preview` | Live |
| Ratings, flags, labels, captions | `set_metadata` | Live |
| Keywords | `edit_keywords`, `list_keywords` | Live |
| Folders and collections | `list_folders`, `list_collections`, `create_collection`, `update_collection`, `delete_collection` | Live |
| Virtual copies | `create_virtual_copies` | Live |
| Import | `import_photos` | Live with up to 200 photos |
| Develop sliders | `get_develop_settings`, `set_develop_settings`, `copy_develop_settings` | Live |
| Auto tone, auto white balance, reset | `develop_action` | Live |
| Masks for subject, sky and background | `add_ai_mask` | Live |
| Presets and snapshots | `list_presets`, `apply_preset`, `snapshot` | Live |
| Export | `export_photos`, `job_status` | Live |
| Undo | `undo` | Live |

What it cannot do is in [LIMITATIONS.md](LIMITATIONS.md).
