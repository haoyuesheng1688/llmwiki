param(
  [string]$VaultPath,
  [string]$InboxRelativePath = "LLMWIKI\inbox-to-codex",
  [string]$TargetRelativePath = "sources\obsidian-inbox",
  [switch]$RefreshIndexes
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

function ConvertTo-SafeSourceName([string]$RelativePath) {
  $safe = $RelativePath -replace '[:*?"<>|]', '-'
  return $safe
}

if (-not $VaultPath) {
  $VaultPath = Get-ActiveVaultPath
}

if (-not (Test-Path -LiteralPath $VaultPath)) {
  throw "VaultPath does not exist: $VaultPath"
}

$inboxPath = Join-Path $VaultPath $InboxRelativePath
$targetRoot = Join-Path $RepoRoot $TargetRelativePath
New-Item -ItemType Directory -Path $inboxPath, $targetRoot -Force | Out-Null

$markdownFiles = @(
  Get-ChildItem -LiteralPath $inboxPath -Recurse -Force -File -Filter "*.md" |
    Where-Object { $_.FullName -notmatch '\\.obsidian\\' }
)

$copied = foreach ($file in $markdownFiles) {
  $rel = Get-RelativePath $inboxPath $file.FullName
  $target = Join-Path $targetRoot (ConvertTo-SafeSourceName $rel)
  $targetDir = Split-Path -Parent $target
  New-Item -ItemType Directory -Path $targetDir -Force | Out-Null

  $content = Get-Content -LiteralPath $file.FullName -Raw
  $wrapped = @(
    "---",
    "title: `"$($file.BaseName.Replace('"',''''))`"",
    "kind: obsidian-inbox",
    "createdAt: `"$((Get-Date).ToString("o"))`"",
    "obsidianVault: `"$VaultPath`"",
    "obsidianSource: `"$InboxRelativePath\$rel`"",
    "---",
    "",
    $content
  ) -join "`n"

  Set-Content -LiteralPath $target -Value $wrapped -Encoding UTF8
  $hash = Get-FileHash -LiteralPath $target -Algorithm SHA256
  [pscustomobject]@{
    source = "$InboxRelativePath\$rel"
    target = Get-RelativePath $RepoRoot $target
    bytes = (Get-Item -LiteralPath $target).Length
    sha256 = $hash.Hash
  }
}

$manifest = [pscustomobject]@{
  generatedAt = (Get-Date).ToString("o")
  vaultPath = $VaultPath
  inboxRelativePath = $InboxRelativePath
  targetRelativePath = $TargetRelativePath
  copiedCount = @($copied).Count
  files = @($copied)
}

$manifestPath = Join-Path $targetRoot "OBSIDIAN_INBOX_MANIFEST.json"
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

if ($RefreshIndexes) {
  npm run gitnexus:analyze
  npm run graphify -- update .
  npm run llmwiki:status
}

[pscustomobject]@{
  vaultPath = $VaultPath
  inboxPath = $inboxPath
  targetRoot = $targetRoot
  copiedCount = @($copied).Count
  manifest = $manifestPath
} | ConvertTo-Json -Depth 4
