param(
  [string]$ImportRoot = "D:\skills\codex\LLMWIKI\project-imports\global-new-project"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$RepoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$ImportRoot = [System.IO.Path]::GetFullPath($ImportRoot)
$skillIndexPath = Join-Path $ImportRoot "IMPORTED_SKILL_INDEX.json"
$knowledgeIndexPath = Join-Path $ImportRoot "IMPORTED_KNOWLEDGE_INDEX.json"

if (-not (Test-Path -LiteralPath $skillIndexPath)) {
  throw "Missing skill index: $skillIndexPath"
}
if (-not (Test-Path -LiteralPath $knowledgeIndexPath)) {
  throw "Missing knowledge index: $knowledgeIndexPath"
}

function Get-Domain([string]$Name, [string]$Path, [string]$Description) {
  $text = "$Name $Path $Description".ToLowerInvariant()
  if ($text -match 'tia|wincc|200smart|s7-|hmi|plc|hmismart') { return "PLC-TIA-HMI" }
  if ($text -match 'office|excel|word|wps|weather|psychrometric') { return "Office-Word-Excel-WPS" }
  if ($text -match 'aspen|solidworks|eplan|autocad|photoshop|1stopt') { return "Engineering-Desktop-Automation" }
  if ($text -match 'ubuntu|wsl|linux') { return "OS-Environment-Control" }
  return "General-Codex-Workflow"
}

function Get-ShortText([string]$Text, [int]$Max = 180) {
  if ([string]::IsNullOrWhiteSpace($Text)) { return "" }
  $oneLine = ($Text -replace '\s+', ' ').Trim()
  if ($oneLine.Length -le $Max) { return $oneLine }
  return $oneLine.Substring(0, $Max - 3) + "..."
}

function Read-SkillFrontmatter([string]$FullPath) {
  $result = [ordered]@{ name = ""; description = "" }
  if (-not (Test-Path -LiteralPath $FullPath)) { return [pscustomobject]$result }
  $raw = Get-Content -LiteralPath $FullPath -Raw -ErrorAction SilentlyContinue
  if ($raw -match "(?m)^name:\s*(.+?)\s*$") { $result.name = $Matches[1].Trim().Trim('"') }
  if ($raw -match "(?m)^description:\s*(.+?)\s*$") { $result.description = $Matches[1].Trim().Trim('"') }
  return [pscustomobject]$result
}

function Get-PromotionPriority([string]$Domain, [string]$Name, [string]$Description) {
  $text = "$Name $Description".ToLowerInvariant()
  if ($text -match 'office|excel|word|wps|weather|tia|wincc|200smart|plc|hmi|closed-loop|verify|active') {
    return "high"
  }
  if ($Domain -eq "Engineering-Desktop-Automation") { return "medium" }
  return "low"
}

function TableRow($Values) {
  $escaped = foreach ($v in $Values) {
    ([string]$v) -replace '\|', '\|' -replace "`r?`n", " "
  }
  return "| " + ($escaped -join " | ") + " |"
}

function Get-JsonValue($Object, [string]$Name) {
  return $Object.PSObject.Properties[$Name].Value
}

$skills = @(Get-Content -LiteralPath $skillIndexPath -Raw | ConvertFrom-Json | ForEach-Object { $_ })
$knowledge = @(Get-Content -LiteralPath $knowledgeIndexPath -Raw | ConvertFrom-Json | ForEach-Object { $_ })

$skillRecords = foreach ($skill in $skills) {
  $skillPath = [string](Get-JsonValue $skill "path")
  $skillName = [string](Get-JsonValue $skill "name")
  $skillSourceType = [string](Get-JsonValue $skill "sourceType")
  $skillRecommendation = [string](Get-JsonValue $skill "recommendation")
  $skillDescription = [string](Get-JsonValue $skill "description")
  $fullPath = Join-Path $ImportRoot $skillPath
  $frontmatter = Read-SkillFrontmatter $fullPath
  $name = if ($frontmatter.name) { $frontmatter.name } else { $skillName }
  $description = if ($frontmatter.description) { $frontmatter.description } else { $skillDescription }
  $domain = Get-Domain $name $skillPath $description
  $prefix = Split-Path -Parent $skillPath
  $topFolder = ($skillPath -split '\\')[0]
  $relatedKnowledge = @($knowledge | Where-Object {
    $kp = [string](Get-JsonValue $_ "path")
    $kp.StartsWith($prefix) -or $kp.StartsWith($topFolder + "\")
  })
  $scriptCount = @($relatedKnowledge | Where-Object { $_.sourceType -eq "script" }).Count
  $knowledgeCount = @($relatedKnowledge | Where-Object { $_.sourceType -ne "script" }).Count
  [pscustomobject]@{
    name = $name
    domain = $domain
    sourceType = $skillSourceType
    path = $skillPath
    recommendation = $skillRecommendation
    description = $description
    shortDescription = Get-ShortText $description 220
    relatedScriptCount = $scriptCount
    relatedKnowledgeCount = $knowledgeCount
    promotionPriority = Get-PromotionPriority $domain $name $description
  }
}

$uniqueNames = $skillRecords | Group-Object name | ForEach-Object {
  $ordered = @($_.Group | Sort-Object @{ Expression = { if ($_.sourceType -eq "root-global-skill") { 0 } else { 1 } } }, path)
  $primary = $ordered[0]
  [pscustomobject]@{
    name = $_.Name
    domain = $primary.domain
    primaryPath = $primary.path
    allPaths = (@($ordered | ForEach-Object { $_.path }) -join "; ")
    duplicateCount = @($ordered).Count
    description = $primary.shortDescription
    promotionPriority = $primary.promotionPriority
    promotionStatus = "candidate-only"
    promotionPolicy = "promote-on-demand"
  }
}

$knowledgeRecords = foreach ($item in $knowledge) {
  $itemPath = [string](Get-JsonValue $item "path")
  $itemSourceType = [string](Get-JsonValue $item "sourceType")
  $itemRecommendation = [string](Get-JsonValue $item "recommendation")
  $itemBytes = [int64](Get-JsonValue $item "bytes")
  $domain = Get-Domain "" $itemPath ""
  [pscustomobject]@{
    path = $itemPath
    domain = $domain
    sourceType = $itemSourceType
    recommendation = $itemRecommendation
    bytes = $itemBytes
  }
}

$digestDir = Join-Path $RepoRoot "sources/imported-global-new-project/digests"
$docsPath = Join-Path $RepoRoot "docs/IMPORTED_GLOBAL_DIGEST.md"
New-Item -ItemType Directory -Path $digestDir, (Split-Path -Parent $docsPath) -Force | Out-Null

$generatedAt = (Get-Date).ToString("o")
$domainSummaryRows = @($skillRecords | Group-Object domain | Sort-Object Name | ForEach-Object {
  $domainName = $_.Name
  $skillCount = $_.Count
  $kCount = @($knowledgeRecords | Where-Object { $_.domain -eq $domainName }).Count
  TableRow @($domainName, $skillCount, $kCount)
})

$skillRows = @($skillRecords | Sort-Object domain,name,path | ForEach-Object {
  TableRow @($_.name, $_.domain, $_.sourceType, $_.path, $_.relatedScriptCount, $_.relatedKnowledgeCount, $_.shortDescription)
})

$uniqueRows = @($uniqueNames | Sort-Object domain,name | ForEach-Object {
  TableRow @($_.name, $_.domain, $_.primaryPath, $_.duplicateCount, $_.promotionPriority, $_.promotionStatus, $_.description)
})

$knowledgeRows = @($knowledgeRecords | Sort-Object domain,sourceType,path | ForEach-Object {
  TableRow @($_.domain, $_.sourceType, $_.path, $_.bytes, $_.recommendation)
})

$scriptRows = @($knowledgeRecords | Where-Object { $_.sourceType -eq "script" } | Sort-Object domain,path | ForEach-Object {
  $risk = if ($_.path -match 'active|compile|import|export|invoke|run|capture|probe') {
    "run only with target app/session confirmed"
  } else {
    "read before reuse"
  }
  TableRow @($_.domain, $_.path, $_.bytes, $risk)
})

$overview = @(
  "---",
  'title: "Imported Global Skills Overview"',
  "kind: overview",
  "createdAt: `"$generatedAt`"",
  "---",
  "",
  "# Imported Global Skills Overview",
  "",
  "This digest converts imported global skills into LLMWIKI-local reference sources.",
  "Imported skills remain candidate skills. LLMWIKI-local rules and self-learning-code-intelligence take priority.",
  "",
  "## Counts",
  "",
  "- Imported skill records: $($skillRecords.Count)",
  "- Unique skill names: $(@($uniqueNames).Count)",
  "- Knowledge/script records: $($knowledgeRecords.Count)",
  "",
  "## Domains",
  "",
  "| Domain | Skill records | Knowledge records |",
  "| --- | ---: | ---: |",
  ($domainSummaryRows -join "`n"),
  "",
  "## Skill Records",
  "",
  "| Skill | Domain | Source type | Path | Scripts | Knowledge | Description |",
  "| --- | --- | --- | --- | ---: | ---: | --- |",
  ($skillRows -join "`n")
) -join "`n"
Set-Content -LiteralPath (Join-Path $digestDir "imported-skills-overview.md") -Value $overview -Encoding UTF8

$knowledgeMap = @(
  "---",
  'title: "Imported Global Knowledge Map"',
  "kind: overview",
  "createdAt: `"$generatedAt`"",
  "---",
  "",
  "# Imported Global Knowledge Map",
  "",
  "This digest maps imported framework readmes, reference docs, and reusable scripts.",
  "Script bodies are not embedded; paths and risk notes are used as retrieval pointers.",
  "",
  "## Knowledge And Reference Records",
  "",
  "| Domain | Type | Path | Bytes | Recommendation |",
  "| --- | --- | --- | ---: | --- |",
  ($knowledgeRows -join "`n"),
  "",
  "## Script Retrieval Pointers",
  "",
  "| Domain | Script path | Bytes | Risk note |",
  "| --- | --- | ---: | --- |",
  ($scriptRows -join "`n")
) -join "`n"
Set-Content -LiteralPath (Join-Path $digestDir "imported-knowledge-map.md") -Value $knowledgeMap -Encoding UTF8

$patternRows = @(
  (TableRow @("Active desktop session first", "A skill targets Word, Excel, WPS, TIA, WinCC, Aspen, AutoCAD, Photoshop, SolidWorks, or EPLAN", "Attach to the running app and prove read/write state before packaging or refactoring", "Office, PLC-TIA-HMI, Engineering-Desktop-Automation")),
  (TableRow @("Copy-only import boundary", "A reusable global asset is imported into LLMWIKI", "Copy into project-imports and generate indexes; never mutate the source project", "General-Codex-Workflow")),
  (TableRow @("Candidate skill boundary", "Imported skill exists but has not been promoted", "Use as reference; promote only on repeated use or explicit user request", "All imported domains")),
  (TableRow @("Windows path and encoding safety", "Chinese paths or payloads are used in scripts", "Prefer ASCII machine paths and UTF-8 file writes; pass non-ASCII text through safe channels", "Office, Obsidian, PLC-TIA-HMI")),
  (TableRow @("Script before rewrite", "A reusable script already exists in imported assets", "Read and call the existing script instead of retyping automation logic", "All imported domains")),
  (TableRow @("Proof before success claim", "Automation modifies a live app, VM, workbook, document, or index", "Capture read-back, status, or generated manifest before reporting success", "All imported domains")),
  (TableRow @("No global setup by default", "A tool suggests global MCP/editor/hook setup", "Use project-local wrappers unless the user explicitly asks for global registration", "LLMWIKI, Graphify, GitNexus"))
)

$correctionPatterns = @(
  "---",
  'title: "Imported Global Correction Patterns"',
  "kind: concept",
  "createdAt: `"$generatedAt`"",
  "---",
  "",
  "# Imported Global Correction Patterns",
  "",
  "These are reusable correction patterns extracted from imported global skills and local LLMWIKI integration work.",
  "",
  "## Patterns",
  "",
  "| Pattern | Use when | Default correction | Related domains |",
  "| --- | --- | --- | --- |",
  ($patternRows -join "`n")
) -join "`n"
Set-Content -LiteralPath (Join-Path $digestDir "imported-correction-patterns.md") -Value $correctionPatterns -Encoding UTF8

$promotion = @(
  "---",
  'title: "Imported Global Promotion Candidates"',
  "kind: comparison",
  "createdAt: `"$generatedAt`"",
  "---",
  "",
  "# Imported Global Promotion Candidates",
  "",
  "Imported skills are not automatically promoted. This table defines the default candidate state and the primary path to inspect when a task matches.",
  "",
  "## Candidate Table",
  "",
  "| Skill | Domain | Primary path | Source count | Priority | Status | Summary |",
  "| --- | --- | --- | ---: | --- | --- | --- |",
  ($uniqueRows -join "`n"),
  "",
  "## Promotion Rule",
  "",
  "Promote a candidate into the main LLMWIKI skills directory only when the user explicitly asks for it or when repeated local use proves it belongs in this project's active capability surface."
) -join "`n"
Set-Content -LiteralPath (Join-Path $digestDir "imported-promotion-candidates.md") -Value $promotion -Encoding UTF8

$doc = @(
  "# Imported Global Digest",
  "",
  "Generated: $generatedAt",
  "",
  "Source import: `project-imports/global-new-project/`",
  "",
  "## Policy",
  "",
  "- LLMWIKI-local skills and rules take priority.",
  "- Imported skills are candidate skills, not active project skills.",
  "- Scripts are referenced by path and risk note; script bodies are not embedded into LLM Wiki digest sources.",
  "- Promotion into skills/ is explicit and on demand.",
  "",
  "## Summary",
  "",
  "- Imported skill records: $($skillRecords.Count)",
  "- Unique skill names: $(@($uniqueNames).Count)",
  "- Knowledge/reference/script records: $($knowledgeRecords.Count)",
  "",
  "## Domains",
  "",
  "| Domain | Skill records |",
  "| --- | ---: |",
  (@($skillRecords | Group-Object domain | Sort-Object Name | ForEach-Object { TableRow @($_.Name, $_.Count) }) -join "`n"),
  "",
  "## Candidate Skills",
  "",
  "| Skill | Domain | Primary path | Source count | Priority | Status | Summary |",
  "| --- | --- | --- | ---: | --- | --- | --- |",
  ($uniqueRows -join "`n"),
  "",
  "## Digest Sources",
  "",
  "- sources/imported-global-new-project/digests/imported-skills-overview.md",
  "- sources/imported-global-new-project/digests/imported-knowledge-map.md",
  "- sources/imported-global-new-project/digests/imported-correction-patterns.md",
  "- sources/imported-global-new-project/digests/imported-promotion-candidates.md"
) -join "`n"
Set-Content -LiteralPath $docsPath -Value $doc -Encoding UTF8

$json = [pscustomobject]@{
  generatedAt = $generatedAt
  importRoot = $ImportRoot
  skillRecordCount = $skillRecords.Count
  uniqueSkillCount = @($uniqueNames).Count
  knowledgeRecordCount = $knowledgeRecords.Count
  domains = @($skillRecords | Group-Object domain | Sort-Object Name | ForEach-Object {
    [pscustomobject]@{ domain = $_.Name; skillRecordCount = $_.Count }
  })
  candidates = @($uniqueNames | Sort-Object domain,name)
}
$json | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $ImportRoot "IMPORTED_DIGEST_INDEX.json") -Encoding UTF8

[pscustomobject]@{
  skillRecords = $skillRecords.Count
  uniqueSkills = @($uniqueNames).Count
  knowledgeRecords = $knowledgeRecords.Count
  digestDir = $digestDir
  docsPath = $docsPath
} | ConvertTo-Json -Depth 4
