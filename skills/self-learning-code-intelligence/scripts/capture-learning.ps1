param(
  [Parameter(Mandatory = $true)]
  [string]$Title,

  [Parameter(Mandatory = $true)]
  [string]$Summary,

  [string]$Decisions = "",
  [string]$Corrections = "",
  [string]$OpenQuestions = "",
  [switch]$CompileReview
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$SkillRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$RepoRoot = Split-Path -Parent (Split-Path -Parent $SkillRoot)
Set-Location $RepoRoot

function New-Slug([string]$Text) {
  $slug = $Text.ToLowerInvariant() -replace '[^a-z0-9\u4e00-\u9fff]+', '-'
  $slug = $slug.Trim('-')
  if ([string]::IsNullOrWhiteSpace($slug)) { return "learning-note" }
  return $slug.Substring(0, [Math]::Min(60, $slug.Length)).Trim('-')
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$dir = Join-Path $RepoRoot "sources/agent-learning"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$path = Join-Path $dir "$stamp-$(New-Slug $Title).md"

$body = @"
---
title: "$Title"
kind: agent-learning
createdAt: "$(Get-Date -Format o)"
project: "LLMWIKI"
---

# $Title

## Summary

$Summary

## Decisions

$Decisions

## Corrections

$Corrections

## Open Questions

$OpenQuestions

## Local Intelligence Refresh

- GitNexus: refresh requested
- Graphify: refresh requested
- LLM Wiki: source captured; compile review only when explicitly requested or configured
"@

Set-Content -LiteralPath $path -Value $body -Encoding UTF8
Write-Host "Captured learning source: $path"

npm run gitnexus:analyze
npm run graphify -- update .
npm run llmwiki:status

if ($CompileReview) {
  npm run llmwiki -- compile --review --lang zh-CN
}
