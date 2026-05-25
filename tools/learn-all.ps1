param(
  [switch]$SkipObsidian,
  [switch]$SkipLlmWikiCompile,
  [switch]$SkipCapture
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$RepoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $RepoRoot

$Results = [System.Collections.Generic.List[object]]::new()

function Invoke-LearnStep {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Name,

    [Parameter(Mandatory = $true)]
    [scriptblock]$Command
  )

  $startedAt = Get-Date
  Write-Host ""
  Write-Host "=== $Name ==="

  try {
    & $Command
    if ($LASTEXITCODE -is [int] -and $LASTEXITCODE -ne 0) {
      throw "Step exited with code $LASTEXITCODE"
    }

    $Results.Add([pscustomobject]@{
      name = $Name
      status = "ok"
      startedAt = $startedAt.ToString("o")
      durationSeconds = [Math]::Round(((Get-Date) - $startedAt).TotalSeconds, 2)
    }) | Out-Null
  }
  catch {
    $Results.Add([pscustomobject]@{
      name = $Name
      status = "failed"
      startedAt = $startedAt.ToString("o")
      durationSeconds = [Math]::Round(((Get-Date) - $startedAt).TotalSeconds, 2)
      error = $_.Exception.Message
    }) | Out-Null
    throw
  }
  finally {
    $global:LASTEXITCODE = 0
  }
}

$RunStartedAt = Get-Date

if (-not $SkipObsidian) {
  Invoke-LearnStep "Obsidian inbox sync" {
    npm run obsidian:sync
  }
}

Invoke-LearnStep "Imported global asset digest" {
  npm run digest:imported
}

if (-not $SkipLlmWikiCompile) {
  Invoke-LearnStep "LLM Wiki review compile" {
    npm run llmwiki -- compile --review --lang zh-CN
  }
}

Invoke-LearnStep "GitNexus analyze" {
  npm run gitnexus:analyze
}

Invoke-LearnStep "Graphify update" {
  npm run graphify -- update .
}

Invoke-LearnStep "LLM Wiki status" {
  npm run llmwiki:status
}

Invoke-LearnStep "GitNexus status" {
  npm run gitnexus:status
}

New-Item -ItemType Directory -Force -Path (Join-Path $RepoRoot "logs") | Out-Null
$ReportPath = Join-Path $RepoRoot "logs/learn-all-last-run.json"

function Write-RunReport {
  $report = [pscustomobject]@{
    generatedAt = (Get-Date).ToString("o")
    repoRoot = $RepoRoot
    durationSeconds = [Math]::Round(((Get-Date) - $RunStartedAt).TotalSeconds, 2)
    skipped = [pscustomobject]@{
      obsidian = [bool]$SkipObsidian
      llmWikiCompile = [bool]$SkipLlmWikiCompile
      capture = [bool]$SkipCapture
    }
    results = @($Results)
  }

  $report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding UTF8
}

Write-RunReport

Invoke-LearnStep "Publish intelligence to Obsidian" {
  npm run obsidian:publish-intelligence
}

Write-RunReport
Write-Host ""
Write-Host "Run report: $ReportPath"

if (-not $SkipCapture) {
  Invoke-LearnStep "Capture one-click learning note" {
    powershell -NoProfile -ExecutionPolicy Bypass -File skills/self-learning-code-intelligence/scripts/capture-learning.ps1 `
      -Title "One-click automatic digestion entry" `
      -Summary "Ran the project-local one-click digestion loop. It syncs the Obsidian inbox, digests imported global assets, compiles LLM Wiki in review mode, refreshes GitNexus and Graphify, publishes project intelligence to Obsidian, and checks status." `
      -Decisions "Use npm run learn:all as the default automatic digestion entry. Keep imported global skills candidate-only, keep Obsidian ingestion limited to inbox-to-codex, and keep run reports under logs." `
      -Corrections "Do not print or persist secrets. Do not modify the global source project. Do not promote imported skills unless explicitly requested or repeatedly used." `
      -OpenQuestions "If the LLM Wiki compiler reports all sources are up to date, treat that as a clean no-op rather than a failure."
  }
}

Write-RunReport

Write-Host ""
Write-Host "=== Publish final run report to Obsidian ==="
npm run obsidian:publish-intelligence

Write-Host ""
Write-Host "One-click learning digestion completed."
