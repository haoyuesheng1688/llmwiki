param(
  [Parameter(Mandatory = $true)]
  [string]$SourcePath,

  [string]$OutputPath,
  [string]$BlockDisplayName
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $SourcePath)) {
  throw "Source AWL file not found: $SourcePath"
}

$SourcePath = (Resolve-Path -LiteralPath $SourcePath).Path

function Test-IsUtf8 {
  param(
    [byte[]]$Bytes
  )

  try {
    $strictUtf8 = New-Object System.Text.UTF8Encoding($false, $true)
    [void]$strictUtf8.GetString($Bytes)
    return $true
  } catch {
    return $false
  }
}

$bytes = [System.IO.File]::ReadAllBytes($SourcePath)
$utf8 = New-Object System.Text.UTF8Encoding($false, $false)
$defaultEncoding = [System.Text.Encoding]::Default

if (Test-IsUtf8 -Bytes $bytes) {
  $text = $utf8.GetString($bytes)
} else {
  $text = $defaultEncoding.GetString($bytes)
}

$text = $text.TrimStart([char]0xFEFF)
$text = [System.Text.RegularExpressions.Regex]::Replace(
  $text,
  '^\?+(?=(SUBROUTINE_BLOCK|ORGANIZATION_BLOCK)\b)',
  ''
)

if ($BlockDisplayName) {
  $text = [System.Text.RegularExpressions.Regex]::Replace(
    $text,
    '^(SUBROUTINE_BLOCK\s+)([^:\r\n]+)(:SBR\d+\s*)$',
    ('$1' + $BlockDisplayName + '$3'),
    [System.Text.RegularExpressions.RegexOptions]::Multiline
  )
}

if (-not $OutputPath) {
  if ($BlockDisplayName) {
    $OutputFileName = "$BlockDisplayName.awl"
  } else {
    $OutputFileName = [System.IO.Path]::GetFileName($SourcePath)
  }
  $OutputPath = Join-Path (Split-Path -Parent $SourcePath) $OutputFileName
}

$OutputDirectory = Split-Path -Parent $OutputPath
if ($OutputDirectory -and -not (Test-Path -LiteralPath $OutputDirectory)) {
  New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
}

[System.IO.File]::WriteAllText($OutputPath, $text, $defaultEncoding)

[PSCustomObject]@{
  SourcePath = $SourcePath
  OutputPath = (Resolve-Path -LiteralPath $OutputPath).Path
  Encoding = $defaultEncoding.WebName
  BlockDisplayName = $BlockDisplayName
}
