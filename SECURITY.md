# Security Policy

## Supported versions

| Version | Supported |
|---|---|
| 0.1.x | Yes |

## Reporting a vulnerability

**Do not open a public issue.** Report privately through
[GitHub security advisories](https://github.com/axcel-blade/Lightroom-MCP/security/advisories/new).

Include the affected version or commit, the steps to reproduce it, and the impact.

## Especially in scope

- Reading or writing files outside `LIGHTROOM_MCP_ALLOWED_PATHS`
- Running arbitrary Lua or shell commands
- Tools reporting success for work that did not happen

The security design is in [docs/SECURITY.md](docs/SECURITY.md).
