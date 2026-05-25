Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Node = Join-Path $Root "node_modules/node/bin/node.exe"
$Cli = Join-Path $Root "node_modules/llm-wiki-compiler/dist/cli.js"

if (-not (Test-Path $Node)) {
  throw "Missing project-local Node 24. Run: npm install"
}
if (-not (Test-Path $Cli)) {
  throw "Missing llm-wiki-compiler. Run: npm install"
}

if ($args.Count -gt 0 -and $args[0] -eq "--node-version") {
  & $Node --version
  exit $LASTEXITCODE
}

Set-Location $Root
& $Node $Cli @args
