<# Checks the runtime, Lightroom Classic, the plugin, the connection and the Claude Desktop config. #>
. "$PSScriptRoot\common.ps1"
$ErrorActionPreference = 'Continue'

Write-Step 'Runtime'
Test-Node | Out-Null; Test-Pnpm | Out-Null
Write-Ok "Windows $([Environment]::OSVersion.Version), PowerShell $($PSVersionTable.PSVersion)"
if (Test-Path (Join-Path $ProjectRoot 'dist\index.js')) { Write-Ok 'Server built' } else { Write-Fail 'Server not built. Run: pnpm build' }

Write-Step 'Lightroom Classic'
$exe = Join-Path $env:ProgramFiles 'Adobe\Adobe Lightroom Classic\Lightroom.exe'
if (Test-Path $exe) { Write-Ok "Installed, version $((Get-Item $exe).VersionInfo.ProductVersion)" } else { Write-Warn2 "Not found at $exe" }
if (Get-Process Lightroom -ErrorAction SilentlyContinue) { Write-Ok 'Running' } else { Write-Warn2 'Not running' }

Write-Step 'Plugin'
$plugin = Join-Path $env:APPDATA 'Adobe\Lightroom\Modules\LightroomMCP.lrplugin'
if (Test-Path $plugin) { Write-Ok "Installed at $plugin" }
else { Write-Warn2 'Not in the Modules folder. This is fine if you added it yourself in File > Plug-in Manager.' }
$status = Join-Path $env:USERPROFILE '.lightroom-mcp\bridge\status.json'
if (Test-Path $status) {
  $age = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - (Get-Content $status -Raw | ConvertFrom-Json).time
  if ($age -lt 15) { Write-Ok 'Connected' }
  else { Write-Fail "No sign of the plugin for $([int]$age) seconds. Close any dialog in Lightroom, then choose File > Plug-in Extras > Start MCP bridge." }
} else { Write-Fail 'The plugin is not running. Restart Lightroom Classic.' }

Write-Step 'Claude Desktop config'
$config = Join-Path $env:APPDATA 'Claude\claude_desktop_config.json'
if (Test-Path $config) {
  $entry = (Get-Content $config -Raw | ConvertFrom-Json).mcpServers.lightroom
  if ($entry) { Write-Ok "Server added: $($entry.args -join ' ')" } else { Write-Warn2 'No "lightroom" server in claude_desktop_config.json' }
} else { Write-Warn2 "$config not found" }
