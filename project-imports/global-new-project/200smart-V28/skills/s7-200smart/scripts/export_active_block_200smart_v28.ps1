param(
  [Parameter(Mandatory = $true)]
  [string]$OutputPath,

  [int]$WaitSeconds = 2,
  [string]$ScreenshotPath
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\mwsmart_v28_common.ps1"

$proc = Get-MWSmartProcess
$parent = Split-Path -Parent $OutputPath
if ($parent -and -not (Test-Path -LiteralPath $parent)) {
  New-Item -ItemType Directory -Path $parent -Force | Out-Null
}

Set-MWSmartForeground -Handle $proc.MainWindowHandle
Start-Sleep -Milliseconds 300
Invoke-MWSmartShortcut -Shortcut "Esc"
Start-Sleep -Milliseconds 200
Invoke-MWSmartShortcut -Shortcut "Ctrl+F3"
Start-Sleep -Milliseconds 900

$exportDialog = Get-MWSmartVisibleDialogs -ProcessId $proc.Id -ExcludeHandle $proc.MainWindowHandle | Select-Object -First 1
if (-not $exportDialog) {
  throw "Export dialog not found after Ctrl+F3. Make sure the target block tab is active in 200SMART."
}

Set-MWSmartForeground -Handle $exportDialog.Handle
Start-Sleep -Milliseconds 200
Set-MWSmartDialogPath -Path $OutputPath
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
Start-Sleep -Seconds $WaitSeconds

if (-not (Test-Path -LiteralPath $OutputPath)) {
  throw "Export did not produce the expected file: $OutputPath"
}

$outputLines = Get-MWSmartOutputWindowLines

if ($ScreenshotPath) {
  Save-MWSmartWindowScreenshot -Handle $proc.MainWindowHandle -OutputPath $ScreenshotPath | Out-Null
}

[PSCustomObject]@{
  ProcessId = $proc.Id
  WindowTitle = $proc.MainWindowTitle
  OutputPath = (Resolve-Path -LiteralPath $OutputPath).Path
  OutputWindow = $outputLines
  ExportSucceeded = (($outputLines -join "`n") -match "\u5BFC\u51FA\u6210\u529F|export succeeded|success")
  ScreenshotPath = $ScreenshotPath
}
