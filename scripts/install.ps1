<#
.SYNOPSIS
  Installs dependencies, builds the server, installs the Lightroom plugin and prints the MCP client configuration.
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\install.ps1
#>
param([switch]$NoPlugin)
. "$PSScriptRoot\common.ps1"

Write-Step 'Checking prerequisites'
if (-not (Test-Node)) { exit 1 }
if (-not (Test-Pnpm)) { exit 1 }

Write-Step 'Installing dependencies'
Invoke-Pnpm @('install', '--frozen-lockfile')
Write-Step 'Building'
Invoke-Pnpm @('build')
if (-not $NoPlugin) {
  Write-Step 'Installing the Lightroom plugin'
  Invoke-Pnpm @('install-plugin')
}

Write-Step 'Add this to your MCP client config, such as %APPDATA%\Claude\claude_desktop_config.json:'
$entry = Join-Path $ProjectRoot 'dist\index.js'
Write-Host (@{ mcpServers = @{ lightroom = @{ command = 'node'; args = @($entry) } } } | ConvertTo-Json -Depth 6)
Write-Step 'Restart Lightroom Classic, then run scripts\diagnostics.ps1 to check the connection.'
