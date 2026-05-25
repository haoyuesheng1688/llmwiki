Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $Root

Write-Host "Project root: $Root"
Write-Host "Git repository:"
git rev-parse --show-toplevel

Write-Host "`nNode runtime:"
node --version
if (Test-Path "node_modules/.bin/node.cmd") {
  & "tools/llmwiki.ps1" --node-version
}

Write-Host "`nNode tools:"
& "tools/llmwiki.ps1" --help | Select-Object -First 1
& "node_modules/.bin/gitnexus.cmd" --version

Write-Host "`nPython runtime:"
if (-not (Test-Path ".venv/Scripts/python.exe")) {
  throw "Missing .venv. Run: python -m venv .venv"
}
& ".venv/Scripts/python.exe" --version
& ".venv/Scripts/python.exe" -m pip show graphifyy | Select-String -Pattern "Name:|Version:"

Write-Host "`nProject directories:"
@("sources", "wiki", ".llmwiki", ".gitnexus", "graphify-out", "skills", "knowledge", "docs", "tools") |
  ForEach-Object {
    if (Test-Path $_) {
      Write-Host "ok     $_"
    } else {
      Write-Host "create $_"
      New-Item -ItemType Directory -Path $_ | Out-Null
    }
  }

Write-Host "`nDoctor check completed."
