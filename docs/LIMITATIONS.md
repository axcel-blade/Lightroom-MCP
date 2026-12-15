# Limitations

These come from the Lightroom SDK:

- Plugins cannot delete photos. Flag them as rejected, then use **Photo > Delete Rejected Photos**.
- `develop_action` and `add_ai_mask` switch to the Develop module and change the active photo while they run.
- If Lightroom finds no subject or sky for `add_ai_mask`, it opens a warning. Plugins stop until you click **OK**, so every tool fails until then. The same is true of any other open dialog.
- `copy_develop_settings` does not copy masks or healing.
- White balance is not copied between raw and non-raw files, because they use different scales.
- Importing takes about a second per photo. `import_photos` adds five at a time so that other tools can run in between, and each five are one undo step.

These are limits of this project:

- One call handles up to 500 photos: 200 for `import_photos`, 10 for `develop_action`, and 6 for `get_preview`.
- The only masks are subject, sky and background. There are no brush, gradient, people or object masks.
- Background jobs are forgotten when the plugin restarts.
- The cloud-based Lightroom app is not supported.

Not yet tested: the plugin in Lightroom on macOS, and Lightroom Classic versions other than 16.0.1.
