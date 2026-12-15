# Contributing

Thanks for helping improve Lightroom MCP.

## Ground rules

- **pnpm only.** Never commit `package-lock.json` or `yarn.lock`.
- **Never fake success.** A tool reports success only when Lightroom did the work.
- **No arbitrary execution.** Each tool maps to a fixed command in the plugin. Never add one that runs Lua or shell commands from the client.
- Follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Setup

```powershell
corepack enable
pnpm install
pnpm build
pnpm test
```

See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) for the layout and how to add a tool.

## Before opening a pull request

```powershell
pnpm typecheck
pnpm lint
pnpm build
pnpm test
pnpm docs:tools             # if you changed tools
```

If you changed `lightroom-scripts/`, also try it in Lightroom Classic and say which version you used. If you could not, say so.

## Branches and commits

- Branch from `develop` (`feature/...`, `fix/...`, `docs/...`); pull requests target `develop`.
- `main` holds releases. It changes only through `release/...` branches, and `hotfix/...` branches for urgent fixes.
- `main` and `develop` are protected: a pull request needs passing CI and one approval.
- Markdown file names are uppercase, such as `TEST_REPORT.md`.
- Keep commits focused, and say *why* in the message.
- Do not add bots or AI tools as co-authors.
- List user-visible changes under `## Unreleased` in `CHANGELOG.md`.

## Releasing (maintainers)

1. Branch `release/X.Y.Z` from `develop` and merge it into `main` with a pull request, with everything for the release under `## Unreleased` in `CHANGELOG.md`.
2. Run **Actions > Release > Run workflow** on `main` with the version. Tick *dry run* first to preview.
   It updates the version in `package.json` and the plugin, dates the changelog, runs all checks, commits, tags and creates the GitHub Release.
3. **CD** then builds `lightroom-mcp-X.Y.Z.zip`, test-installs it, attaches it to the release and refreshes the site.
4. Merge `main` back into `develop`.

One-time setup: Settings > Pages > Source = **GitHub Actions**. Because `main` is protected, add a `RELEASE_TOKEN` secret
(fine-grained token with *contents* and *actions* write) so the workflow can push the version commit and tag.

## Bugs and ideas

Use the issue templates. For security problems, follow [SECURITY.md](SECURITY.md) instead.
