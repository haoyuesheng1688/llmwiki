param(
  [string]$VaultPath,
  [string]$RelativePath = "LLMWIKI\project-intelligence"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$RepoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $RepoRoot

function Get-ActiveVaultPath {
  $configCandidates = @(
    (Join-Path $env:APPDATA "Obsidian\obsidian.json"),
    (Join-Path $env:APPDATA "obsidian\obsidian.json")
  )

  foreach ($configPath in $configCandidates) {
    if (-not (Test-Path -LiteralPath $configPath)) { continue }
    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    if (-not $config.vaults) { continue }

    $vaults = foreach ($item in $config.vaults.PSObject.Properties) {
      if ($item.Value.path) {
        [pscustomobject]@{
          Path = [string]$item.Value.path
          Open = [bool]($item.Value.open)
          Timestamp = [long]($item.Value.ts)
        }
      }
    }

    $selected = $vaults |
      Sort-Object @{ Expression = { if ($_.Open) { 1 } else { 0 } }; Descending = $true },
                  @{ Expression = { $_.Timestamp }; Descending = $true } |
      Select-Object -First 1

    if ($selected.Path -and (Test-Path -LiteralPath $selected.Path)) {
      return $selected.Path
    }
  }

  throw "Could not discover an active Obsidian vault."
}

function Get-RelativePath([string]$BasePath, [string]$Path) {
  $base = [System.IO.Path]::GetFullPath($BasePath).TrimEnd("\") + "\"
  $uriBase = [Uri]$base
  $uriPath = [Uri]([System.IO.Path]::GetFullPath($Path))
  return [Uri]::UnescapeDataString($uriBase.MakeRelativeUri($uriPath).ToString()).Replace("/", "\")
}

function Set-SharedUtf8Content {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,

    [Parameter(Mandatory = $true)]
    [string]$Value
  )

  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
  $encoding = [System.Text.UTF8Encoding]::new($false)
  $lastError = $null

  for ($attempt = 1; $attempt -le 10; $attempt++) {
    try {
      $stream = [System.IO.File]::Open(
        $Path,
        [System.IO.FileMode]::Create,
        [System.IO.FileAccess]::Write,
        [System.IO.FileShare]::ReadWrite
      )
      try {
        $writer = [System.IO.StreamWriter]::new($stream, $encoding)
        try {
          $writer.Write($Value)
        }
        finally {
          $writer.Dispose()
        }
      }
      finally {
        if ($stream) { $stream.Dispose() }
      }
      return
    }
    catch {
      $lastError = $_
      Start-Sleep -Milliseconds (200 * $attempt)
    }
  }

  throw $lastError
}

function Copy-SharedFile {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Source,

    [Parameter(Mandatory = $true)]
    [string]$Target
  )

  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Target) | Out-Null
  $lastError = $null

  for ($attempt = 1; $attempt -le 10; $attempt++) {
    try {
      $bytes = [System.IO.File]::ReadAllBytes($Source)
      $stream = [System.IO.File]::Open(
        $Target,
        [System.IO.FileMode]::Create,
        [System.IO.FileAccess]::Write,
        [System.IO.FileShare]::ReadWrite
      )
      try {
        $stream.Write($bytes, 0, $bytes.Length)
      }
      finally {
        if ($stream) { $stream.Dispose() }
      }
      return
    }
    catch {
      $lastError = $_
      Start-Sleep -Milliseconds (200 * $attempt)
    }
  }

  throw $lastError
}

function Copy-IfPresent {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Source,

    [Parameter(Mandatory = $true)]
    [string]$Target
  )

  if (-not (Test-Path -LiteralPath $Source)) { return $null }
  Copy-SharedFile -Source $Source -Target $Target
  $item = Get-Item -LiteralPath $Target
  return [pscustomobject]@{
    source = Get-RelativePath $RepoRoot $Source
    target = Get-RelativePath $PublishRoot $Target
    bytes = $item.Length
    sha256 = (Get-FileHash -LiteralPath $Target -Algorithm SHA256).Hash
  }
}

if (-not $VaultPath) {
  $VaultPath = Get-ActiveVaultPath
}

if (-not (Test-Path -LiteralPath $VaultPath)) {
  throw "VaultPath does not exist: $VaultPath"
}

$PublishRoot = Join-Path $VaultPath $RelativePath
$AssetsRoot = Join-Path $PublishRoot "assets"
New-Item -ItemType Directory -Force -Path $PublishRoot, $AssetsRoot | Out-Null

$publishedFiles = [System.Collections.Generic.List[object]]::new()

$graphReportSource = Join-Path $RepoRoot "graphify-out\GRAPH_REPORT.md"
$graphReportTarget = Join-Path $PublishRoot "Graphify Report.md"
if (Test-Path -LiteralPath $graphReportSource) {
  $graphReport = Get-Content -LiteralPath $graphReportSource -Raw
  $graphReportNote = @"
---
title: "Graphify Report"
kind: project-intelligence
source: "graphify-out/GRAPH_REPORT.md"
generatedAt: "$(Get-Date -Format o)"
project: "LLMWIKI"
---

# Graphify Report

$graphReport
"@
  Set-SharedUtf8Content -Path $graphReportTarget -Value $graphReportNote
  $publishedFiles.Add([pscustomobject]@{
    source = "graphify-out\GRAPH_REPORT.md"
    target = Get-RelativePath $PublishRoot $graphReportTarget
    bytes = (Get-Item -LiteralPath $graphReportTarget).Length
    sha256 = (Get-FileHash -LiteralPath $graphReportTarget -Algorithm SHA256).Hash
  }) | Out-Null
}

$graphAssets = @(
  @{ Source = "graphify-out\graph.html"; Target = "assets\graphify-graph.html" },
  @{ Source = "graphify-out\graph.json"; Target = "assets\graphify-graph.json" },
  @{ Source = "graphify-out\manifest.json"; Target = "assets\graphify-manifest.json" }
)

foreach ($asset in $graphAssets) {
  $copied = Copy-IfPresent `
    -Source (Join-Path $RepoRoot $asset.Source) `
    -Target (Join-Path $PublishRoot $asset.Target)
  if ($copied) { $publishedFiles.Add($copied) | Out-Null }
}

$gitNexusStatus = (& npm run gitnexus:status) -join "`n"
$gitNexusMetaPath = Join-Path $RepoRoot ".gitnexus\meta.json"
$gitNexusMeta = $null
if (Test-Path -LiteralPath $gitNexusMetaPath) {
  $gitNexusMeta = Get-Content -LiteralPath $gitNexusMetaPath -Raw | ConvertFrom-Json
}

$stats = if ($gitNexusMeta -and $gitNexusMeta.stats) { $gitNexusMeta.stats } else { $null }
$repoPathValue = if ($gitNexusMeta) { [string]$gitNexusMeta.repoPath } else { "unknown" }
$indexedAtValue = if ($gitNexusMeta) { [string]$gitNexusMeta.indexedAt } else { "unknown" }
$filesValue = if ($stats) { [string]$stats.files } else { "unknown" }
$nodesValue = if ($stats) { [string]$stats.nodes } else { "unknown" }
$edgesValue = if ($stats) { [string]$stats.edges } else { "unknown" }
$communitiesValue = if ($stats) { [string]$stats.communities } else { "unknown" }
$processesValue = if ($stats) { [string]$stats.processes } else { "unknown" }
$embeddingsValue = if ($stats) { [string]$stats.embeddings } else { "unknown" }
$gitNexusNote = @"
---
title: "GitNexus Status"
kind: project-intelligence
source: ".gitnexus/meta.json"
generatedAt: "$(Get-Date -Format o)"
project: "LLMWIKI"
---

# GitNexus Status

## Summary

- Repository: $repoPathValue
- Indexed at: $indexedAtValue
- Files: $filesValue
- Nodes: $nodesValue
- Edges: $edgesValue
- Communities: $communitiesValue
- Processes: $processesValue
- Embeddings: $embeddingsValue

## Status Output

~~~text
$gitNexusStatus
~~~

## Boundary

This note summarizes GitNexus output for Obsidian reading. It does not copy .gitnexus/lbug or parser cache files.
"@

$gitNexusTarget = Join-Path $PublishRoot "GitNexus Status.md"
Set-SharedUtf8Content -Path $gitNexusTarget -Value $gitNexusNote
$publishedFiles.Add([pscustomobject]@{
  source = ".gitnexus\meta.json"
  target = Get-RelativePath $PublishRoot $gitNexusTarget
  bytes = (Get-Item -LiteralPath $gitNexusTarget).Length
  sha256 = (Get-FileHash -LiteralPath $gitNexusTarget -Algorithm SHA256).Hash
}) | Out-Null

$lastRunSource = Join-Path $RepoRoot "logs\learn-all-last-run.json"
$lastRunTarget = Join-Path $PublishRoot "Last Learn All Run.md"
if (Test-Path -LiteralPath $lastRunSource) {
  $lastRun = Get-Content -LiteralPath $lastRunSource -Raw | ConvertFrom-Json
  $lastRunGeneratedAt = [string]$lastRun.generatedAt
  $lastRunDurationSeconds = [string]$lastRun.durationSeconds
  $rows = foreach ($result in $lastRun.results) {
    "| $($result.name) | $($result.status) | $($result.durationSeconds) |"
  }
  $lastRunNote = @"
---
title: "Last Learn All Run"
kind: project-intelligence
source: "logs/learn-all-last-run.json"
generatedAt: "$(Get-Date -Format o)"
project: "LLMWIKI"
---

# Last Learn All Run

- Generated at: $lastRunGeneratedAt
- Duration seconds: $lastRunDurationSeconds

| Step | Status | Seconds |
| --- | --- | ---: |
$($rows -join "`n")
"@
  Set-SharedUtf8Content -Path $lastRunTarget -Value $lastRunNote
  $publishedFiles.Add([pscustomobject]@{
    source = "logs\learn-all-last-run.json"
    target = Get-RelativePath $PublishRoot $lastRunTarget
    bytes = (Get-Item -LiteralPath $lastRunTarget).Length
    sha256 = (Get-FileHash -LiteralPath $lastRunTarget -Algorithm SHA256).Hash
  }) | Out-Null
}

$indexNote = @"
---
title: "LLMWIKI Project Intelligence"
kind: project-intelligence-index
generatedAt: "$(Get-Date -Format o)"
project: "LLMWIKI"
---

# LLMWIKI Project Intelligence

## Current Notes

- [[Graphify Report]]
- [[GitNexus Status]]
- [[Last Learn All Run]]

## Attachments

- [Graphify interactive HTML](assets/graphify-graph.html)
- [Graphify raw graph JSON](assets/graphify-graph.json)
- [Graphify manifest JSON](assets/graphify-manifest.json)

## Update Command

~~~powershell
npm run obsidian:publish-intelligence
~~~

For full digestion plus publishing:

~~~powershell
npm run learn:all
~~~
"@

$indexPath = Join-Path $PublishRoot "README.md"
Set-SharedUtf8Content -Path $indexPath -Value $indexNote
$publishedFiles.Add([pscustomobject]@{
  source = "generated"
  target = Get-RelativePath $PublishRoot $indexPath
  bytes = (Get-Item -LiteralPath $indexPath).Length
  sha256 = (Get-FileHash -LiteralPath $indexPath -Algorithm SHA256).Hash
}) | Out-Null

$manifest = [pscustomobject]@{
  generatedAt = (Get-Date).ToString("o")
  vaultPath = $VaultPath
  publishRoot = $PublishRoot
  files = @($publishedFiles)
}

$manifestPath = Join-Path $PublishRoot "PUBLISH_MANIFEST.json"
Set-SharedUtf8Content -Path $manifestPath -Value ($manifest | ConvertTo-Json -Depth 6)

[pscustomobject]@{
  vaultPath = $VaultPath
  publishRoot = $PublishRoot
  fileCount = @($publishedFiles).Count
  manifest = $manifestPath
} | ConvertTo-Json -Depth 4
