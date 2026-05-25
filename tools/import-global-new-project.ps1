param(
  [string]$SourceRoot = "C:\Users\QF100\Documents\New project",
  [string]$TargetRoot = "D:\skills\codex\LLMWIKI\project-imports\global-new-project",
  [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$SourceRoot = [System.IO.Path]::GetFullPath($SourceRoot)
$TargetRoot = [System.IO.Path]::GetFullPath($TargetRoot)
$sourceInfo = Get-Item -LiteralPath $SourceRoot

if (-not $sourceInfo.PSIsContainer) {
  throw "SourceRoot is not a directory: $SourceRoot"
}

$excludeDirectoryNames = @(
  ".git", "_archive", "_research", "node_modules", ".venv", ".mypy_cache",
  ".pytest_cache", ".cache", "dist", "build", "__pycache__"
)

$rootIncludeFiles = @("README.md", ".gitignore")
$rootIncludeDirs = @("docs", "scripts", "skills")
$reusableNames = @(
  "README.md", "SKILL.md", "AGENTS.md",
  "skills", "knowledge", "docs", "references", "scripts", "assets", "agents"
)

$excludedRootFilePatterns = @(
  "*.txt", "*.json", "*.bat", "*.log", "*.tmp", "*.dump", "*.dmp", "*.png",
  "*.jpg", "*.jpeg", "*.gif", "*.zip", "*.7z"
)

function Get-RelativePath([string]$BasePath, [string]$Path) {
  $baseUri = [Uri]((Join-Path ([System.IO.Path]::GetFullPath($BasePath)) ".") + [System.IO.Path]::DirectorySeparatorChar)
  $pathUri = [Uri]([System.IO.Path]::GetFullPath($Path))
  return [Uri]::UnescapeDataString($baseUri.MakeRelativeUri($pathUri).ToString()).Replace("/", "\")
}

function Test-ExcludedPath([string]$Path) {
  $rel = Get-RelativePath $SourceRoot $Path
  foreach ($name in $excludeDirectoryNames) {
    if ($rel -eq $name -or $rel.StartsWith("$name\")) { return $true }
    if ($rel -match "(^|\\)$([regex]::Escape($name))(\\|$)") { return $true }
  }
  return $false
}

function Add-CopyFile([System.Collections.Generic.List[object]]$Items, [string]$SourceFile, [string]$TargetFile, [string]$Reason) {
  if (Test-ExcludedPath $SourceFile) { return }
  $Items.Add([pscustomobject]@{
    source = $SourceFile
    target = $TargetFile
    relativeSource = Get-RelativePath $SourceRoot $SourceFile
    relativeTarget = Get-RelativePath $TargetRoot $TargetFile
    reason = $Reason
  }) | Out-Null
}

function Add-CopyTree([System.Collections.Generic.List[object]]$Items, [string]$SourceDir, [string]$TargetDir, [string]$Reason) {
  if (-not (Test-Path -LiteralPath $SourceDir)) { return }
  if (Test-ExcludedPath $SourceDir) { return }
  Get-ChildItem -LiteralPath $SourceDir -Recurse -Force -File | ForEach-Object {
    if (-not (Test-ExcludedPath $_.FullName)) {
      $rel = Get-RelativePath $SourceDir $_.FullName
      Add-CopyFile $Items $_.FullName (Join-Path $TargetDir $rel) $Reason
    }
  }
}

$copyItems = [System.Collections.Generic.List[object]]::new()

foreach ($fileName in $rootIncludeFiles) {
  $src = Join-Path $SourceRoot $fileName
  if (Test-Path -LiteralPath $src) {
    Add-CopyFile $copyItems $src (Join-Path $TargetRoot $fileName) "root-entry-file"
  }
}

foreach ($dirName in $rootIncludeDirs) {
  Add-CopyTree $copyItems (Join-Path $SourceRoot $dirName) (Join-Path $TargetRoot $dirName) "root-reusable-directory"
}

Get-ChildItem -LiteralPath $SourceRoot -Force -Directory |
  Where-Object { $excludeDirectoryNames -notcontains $_.Name -and $rootIncludeDirs -notcontains $_.Name } |
  ForEach-Object {
    $sourceRepo = $_.FullName
    $targetRepo = Join-Path $TargetRoot $_.Name

    foreach ($name in $reusableNames) {
      $src = Join-Path $sourceRepo $name
      if (Test-Path -LiteralPath $src -PathType Leaf) {
        Add-CopyFile $copyItems $src (Join-Path $targetRepo $name) "software-repo-reusable-file"
      } elseif (Test-Path -LiteralPath $src -PathType Container) {
        Add-CopyTree $copyItems $src (Join-Path $targetRepo $name) "software-repo-reusable-directory"
      }
    }
  }

$copyItems = @($copyItems | Sort-Object relativeSource -Unique)

$excludedRootFiles = Get-ChildItem -LiteralPath $SourceRoot -Force -File |
  Where-Object {
    $name = $_.Name
    ($rootIncludeFiles -notcontains $name) -and
    ($excludedRootFilePatterns | Where-Object { $name -like $_ })
  } |
  Select-Object FullName, Name, Length, LastWriteTime

if ($DryRun) {
  [pscustomobject]@{
    mode = "dry-run"
    sourceRoot = $SourceRoot
    targetRoot = $TargetRoot
    filesToCopy = $copyItems.Count
    excludedRootFiles = @($excludedRootFiles).Count
    excludedDirectories = $excludeDirectoryNames
  } | ConvertTo-Json -Depth 5
  exit 0
}

if (-not (Test-Path -LiteralPath $TargetRoot)) {
  New-Item -ItemType Directory -Path $TargetRoot -Force | Out-Null
}

$copied = [System.Collections.Generic.List[object]]::new()
foreach ($item in $copyItems) {
  $targetDir = Split-Path -Parent $item.target
  if (-not (Test-Path -LiteralPath $targetDir)) {
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
  }
  Copy-Item -LiteralPath $item.source -Destination $item.target -Force
  $hash = Get-FileHash -LiteralPath $item.target -Algorithm SHA256
  $fileInfo = Get-Item -LiteralPath $item.target
  $copied.Add([pscustomobject]@{
    sourceRelative = $item.relativeSource
    targetRelative = $item.relativeTarget
    reason = $item.reason
    bytes = $fileInfo.Length
    sha256 = $hash.Hash
  }) | Out-Null
}

$skillIndex = Get-ChildItem -LiteralPath $TargetRoot -Recurse -Force -File -Filter "SKILL.md" |
  Sort-Object FullName |
  ForEach-Object {
    $rel = Get-RelativePath $TargetRoot $_.FullName
    $content = Get-Content -LiteralPath $_.FullName -Raw -ErrorAction SilentlyContinue
    $name = [System.IO.Path]::GetFileName((Split-Path -Parent $_.FullName))
    $description = ""
    if ($content -match "(?m)^name:\s*(.+?)\s*$") { $name = $Matches[1].Trim().Trim('"') }
    if ($content -match "(?m)^description:\s*(.+?)\s*$") { $description = $Matches[1].Trim().Trim('"') }
    $sourceType = if ($rel.StartsWith("skills\")) { "root-global-skill" } else { "software-repo-skill" }
    [pscustomobject]@{
      name = $name
      sourceType = $sourceType
      path = $rel
      recommendation = "candidate-skill"
      description = $description
    }
  }

$knowledgeIndex = Get-ChildItem -LiteralPath $TargetRoot -Recurse -Force -File |
  Where-Object {
    $rel = Get-RelativePath $TargetRoot $_.FullName
    ($_.Name -eq "README.md") -or
    ($rel -match "(^|\\)(knowledge|docs|references)(\\|$)") -or
    ($rel -match "(^|\\)scripts\\")
  } |
  Sort-Object FullName |
  ForEach-Object {
    $rel = Get-RelativePath $TargetRoot $_.FullName
    $sourceType = if ($_.Name -eq "README.md") {
      "framework-readme"
    } elseif ($rel -match "(^|\\)scripts\\") {
      "script"
    } else {
      "knowledge-doc"
    }
    [pscustomobject]@{
      path = $rel
      sourceType = $sourceType
      recommendation = if ($sourceType -eq "script") { "direct-reference" } else { "llmwiki-source" }
      bytes = $_.Length
      lastWriteTime = $_.LastWriteTime.ToString("s")
    }
  }

$manifest = [pscustomobject]@{
  generatedAt = (Get-Date).ToString("o")
  sourceRoot = $SourceRoot
  targetRoot = $TargetRoot
  policy = "copy-only; source project must remain unchanged"
  priority = "LLMWIKI project-local skills and rules take precedence; imported assets are references or candidate skills"
  excludedDirectories = $excludeDirectoryNames
  excludedRootFiles = $excludedRootFiles
  copiedFileCount = $copied.Count
  skillCount = @($skillIndex).Count
  knowledgeFileCount = @($knowledgeIndex).Count
  copiedFiles = $copied
}

$manifestPath = Join-Path $TargetRoot "IMPORT_MANIFEST.json"
$skillIndexPath = Join-Path $TargetRoot "IMPORTED_SKILL_INDEX.json"
$knowledgeIndexPath = Join-Path $TargetRoot "IMPORTED_KNOWLEDGE_INDEX.json"
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
$skillIndex | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $skillIndexPath -Encoding UTF8
$knowledgeIndex | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $knowledgeIndexPath -Encoding UTF8

$docsDir = Join-Path $RepoRoot "docs"
$knowledgeDir = Join-Path $RepoRoot "knowledge/imported-global-new-project"
$sourcesDir = Join-Path $RepoRoot "sources/imported-global-new-project"
New-Item -ItemType Directory -Path $docsDir, $knowledgeDir, $sourcesDir -Force | Out-Null

$rootSkillCount = @($skillIndex | Where-Object { $_.sourceType -eq "root-global-skill" }).Count
$repoSkillCount = @($skillIndex | Where-Object { $_.sourceType -eq "software-repo-skill" }).Count

$skillRows = @($skillIndex | ForEach-Object {
  "| $($_.name) | $($_.sourceType) | $($_.path) | $($_.recommendation) |"
})
$knowledgeRows = @($knowledgeIndex | Select-Object -First 80 | ForEach-Object {
  "| $($_.sourceType) | $($_.path) | $($_.bytes) | $($_.recommendation) |"
})

$humanIndexPath = Join-Path $docsDir "IMPORTED_GLOBAL_NEW_PROJECT_INDEX.md"
$humanIndexLines = @(
  "# Imported Global New Project Index",
  "",
  "Source: $SourceRoot",
  "",
  "Target: $TargetRoot",
  "",
  "Generated: $((Get-Date).ToString("yyyy-MM-dd HH:mm:ss"))",
  "",
  "## Policy",
  "",
  "- Source project is copied only; no files are moved or deleted.",
  "- LLMWIKI project-local skills and self-learning-code-intelligence take priority.",
  "- Imported skills are candidate skills and references until promoted explicitly.",
  "- Runtime state, archives, caches, and root proof/probe files are excluded.",
  "",
  "## Summary",
  "",
  "- Copied files: $($copied.Count)",
  "- Imported skills: $(@($skillIndex).Count)",
  "- Root global skills: $rootSkillCount",
  "- Software repo skills: $repoSkillCount",
  "- Knowledge/reference/script files indexed: $(@($knowledgeIndex).Count)",
  "",
  "## Imported Skills",
  "",
  "| Skill | Type | Path | Recommendation |",
  "| --- | --- | --- | --- |",
  ($skillRows -join "`n"),
  "",
  "## Knowledge And Script Index",
  "",
  "Showing first 80 indexed files. Full machine-readable index: project-imports/global-new-project/IMPORTED_KNOWLEDGE_INDEX.json.",
  "",
  "| Type | Path | Bytes | Recommendation |",
  "| --- | --- | ---: | --- |",
  ($knowledgeRows -join "`n"),
  "",
  "## Machine Indexes",
  "",
  "- project-imports/global-new-project/IMPORT_MANIFEST.json",
  "- project-imports/global-new-project/IMPORTED_SKILL_INDEX.json",
  "- project-imports/global-new-project/IMPORTED_KNOWLEDGE_INDEX.json"
)
$humanIndex = $humanIndexLines -join "`n"
Set-Content -LiteralPath $humanIndexPath -Value $humanIndex -Encoding UTF8

$knowledgeReadme = @(
  "# Imported Global New Project Knowledge",
  "",
  "This folder is the LLMWIKI-local reference entrypoint for reusable assets copied",
  "from C:\Users\QF100\Documents\New project.",
  "",
  "Use docs/IMPORTED_GLOBAL_NEW_PROJECT_INDEX.md first. Treat imported material as",
  "reference context or candidate skills. Do not let it override LLMWIKI-local",
  "skills, memory, .env, or project rules."
) -join "`n"
Set-Content -LiteralPath (Join-Path $knowledgeDir "README.md") -Value $knowledgeReadme -Encoding UTF8

$sourceSummary = @(
  "---",
  'title: "Imported Global New Project Reusable Assets"',
  "kind: imported-global-index",
  "createdAt: `"$((Get-Date).ToString("o"))`"",
  "sources:",
  '  - "C:\Users\QF100\Documents\New project"',
  "---",
  "",
  "# Imported Global New Project Reusable Assets",
  "",
  "The LLMWIKI project imported a copy-only reference mirror from the global project",
  "at C:\Users\QF100\Documents\New project.",
  "",
  "The import keeps LLMWIKI-local behavior first. Imported skills are candidate",
  "skills and imported documents are reference material for LLM Wiki, GitNexus, and",
  "Graphify.",
  "",
  "Counts:",
  "",
  "- Copied files: $($copied.Count)",
  "- Imported skills: $(@($skillIndex).Count)",
  "- Root global skills: $rootSkillCount",
  "- Software repo skills: $repoSkillCount",
  "- Indexed knowledge/reference/script files: $(@($knowledgeIndex).Count)",
  "",
  "Primary local index: docs/IMPORTED_GLOBAL_NEW_PROJECT_INDEX.md."
) -join "`n"
Set-Content -LiteralPath (Join-Path $sourcesDir "imported-global-new-project-summary.md") -Value $sourceSummary -Encoding UTF8

[pscustomobject]@{
  mode = "copy"
  sourceRoot = $SourceRoot
  targetRoot = $TargetRoot
  copiedFileCount = $copied.Count
  skillCount = @($skillIndex).Count
  rootGlobalSkillCount = $rootSkillCount
  softwareRepoSkillCount = $repoSkillCount
  knowledgeFileCount = @($knowledgeIndex).Count
  manifest = $manifestPath
  humanIndex = $humanIndexPath
} | ConvertTo-Json -Depth 5
