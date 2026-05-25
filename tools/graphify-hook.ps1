Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Graphify = Join-Path $Root ".venv/Scripts/graphify.exe"
if (-not (Test-Path $Graphify)) {
  exit 0
}

Set-Location $Root
& $Graphify hook-check
exit $LASTEXITCODE
