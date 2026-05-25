Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Graphify = Join-Path $Root ".venv/Scripts/graphify.exe"
if (-not (Test-Path $Graphify)) {
  throw "Missing project-local graphify. Run: .\.venv\Scripts\python.exe -m pip install graphifyy"
}

Set-Location $Root
& $Graphify @args
